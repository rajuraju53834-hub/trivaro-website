/* Trivaro Technologies — site interactions (vanilla JS, no dependencies) */
(function () {
  'use strict';
  const $ = (s, c = document) => c.querySelector(s);
  const $$ = (s, c = document) => Array.from(c.querySelectorAll(s));
  const reduceMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  const CFG = window.TRIVARO || {};

  /* ---------- Analytics (GA4 / GTM), consent-aware, IDs come from site.config.json ---------- */
  window.dataLayer = window.dataLayer || [];
  const hasAnalytics = !!(CFG.ga4 || CFG.gtm);
  let analyticsLoaded = false;
  const CONSENT_KEY = 'trivaro-consent';
  const getConsent = () => { try { return localStorage.getItem(CONSENT_KEY); } catch (e) { return null; } };
  const setConsent = (v) => { try { localStorage.setItem(CONSENT_KEY, v); } catch (e) { /* storage blocked */ } };
  const loadScript = (src) => { const s = document.createElement('script'); s.async = true; s.src = src; document.head.appendChild(s); };
  function loadAnalytics() {
    if (analyticsLoaded || !hasAnalytics) return;
    analyticsLoaded = true;
    if (CFG.gtm) {
      window.dataLayer.push({ 'gtm.start': Date.now(), event: 'gtm.js' });
      loadScript('https://www.googletagmanager.com/gtm.js?id=' + encodeURIComponent(CFG.gtm));
    }
    if (CFG.ga4) {
      window.gtag = function () { window.dataLayer.push(arguments); };
      window.gtag('js', new Date());
      window.gtag('config', CFG.ga4, { anonymize_ip: true });
      loadScript('https://www.googletagmanager.com/gtag/js?id=' + encodeURIComponent(CFG.ga4));
    }
  }
  /** Send a conversion / interaction event to GA4 and the GTM dataLayer (no-op until analytics is allowed). */
  function track(name, params) {
    params = params || {};
    if (!analyticsLoaded) return;
    window.dataLayer.push(Object.assign({ event: name }, params));
    if (window.gtag && CFG.ga4) window.gtag('event', name, params);
  }
  window.trivaroTrack = track;
  if (hasAnalytics) {
    const choice = getConsent();
    if (!CFG.requireConsent || choice === 'granted') loadAnalytics();
    else if (choice !== 'denied') {
      const b = document.createElement('div');
      b.className = 'consent-banner'; b.setAttribute('role', 'dialog'); b.setAttribute('aria-label', 'Cookie preferences');
      b.innerHTML = '<p>We use analytics cookies to understand how visitors use this site. They are only set if you accept. <a href="' + (CFG.privacyUrl || '#') + '">Privacy Policy</a></p><div class="row"><button type="button" class="btn btn-primary" data-c="granted">Accept analytics</button><button type="button" class="btn btn-outline" data-c="denied">Decline</button></div>';
      b.addEventListener('click', (e) => {
        const v = e.target.closest('[data-c]'); if (!v) return;
        setConsent(v.dataset.c); b.remove();
        if (v.dataset.c === 'granted') loadAnalytics();
      });
      document.body.appendChild(b);
    }
  }
  // conversion-relevant clicks
  document.addEventListener('click', (e) => {
    const a = e.target.closest('a'); if (!a) return;
    const href = a.getAttribute('href') || '';
    if (href.startsWith('tel:')) track('click_phone');
    else if (href.startsWith('mailto:')) track('click_email');
    else if (href.includes('wa.me/')) track('click_whatsapp');
    else if (/\/contact\/?(index\.html)?$/.test(href) && a.classList.contains('btn')) track('quote_request_click', { link_text: a.textContent.trim().slice(0, 60), page_path: location.pathname });
  });

  /* ---------- Header: scrolled state + back-to-top ---------- */
  const header = $('.site-header');
  const toTop = $('.fab-top');
  const onScroll = () => {
    const y = window.scrollY;
    if (header) header.classList.toggle('scrolled', y > 8);
    if (toTop) toTop.classList.toggle('show', y > 600);
  };
  window.addEventListener('scroll', onScroll, { passive: true });
  onScroll();
  if (toTop) toTop.addEventListener('click', () => window.scrollTo({ top: 0, behavior: reduceMotion ? 'auto' : 'smooth' }));

  /* ---------- Mobile menu ---------- */
  const burger = $('.burger');
  const menu = $('#mobile-menu');
  const setMenu = (open) => {
    document.body.classList.toggle('nav-open', open);
    burger.setAttribute('aria-expanded', String(open));
    burger.setAttribute('aria-label', open ? 'Close menu' : 'Open menu');
    menu.setAttribute('aria-hidden', String(!open));
    if (open) { const first = $('a', menu); if (first) first.focus(); }
  };
  if (burger && menu) {
    burger.addEventListener('click', () => setMenu(!document.body.classList.contains('nav-open')));
    $$('a', menu).forEach(a => a.addEventListener('click', () => setMenu(false)));
    document.addEventListener('keydown', e => {
      if (e.key === 'Escape' && document.body.classList.contains('nav-open')) { setMenu(false); burger.focus(); }
    });
    window.addEventListener('resize', () => { if (window.innerWidth > 1100 && document.body.classList.contains('nav-open')) setMenu(false); });
  }

  /* ---------- Scroll reveal (staggered 80ms) ---------- */
  const reveals = $$('.reveal');
  // stagger siblings inside the same parent
  const groups = new Map();
  reveals.forEach(el => {
    const p = el.parentElement;
    const i = groups.get(p) || 0;
    el.style.setProperty('--d', Math.min(i, 8) * 80 + 'ms');
    groups.set(p, i + 1);
  });
  const timelines = $$('.timeline');
  if ('IntersectionObserver' in window && !reduceMotion) {
    const revealObs = new IntersectionObserver((entries) => {
      entries.forEach(en => {
        if (en.isIntersecting) { en.target.classList.add('in'); revealObs.unobserve(en.target); }
      });
    }, { threshold: 0.12, rootMargin: '0px 0px -40px 0px' });
    reveals.forEach(el => revealObs.observe(el));
    timelines.forEach(el => revealObs.observe(el));
  } else {
    reveals.concat(timelines).forEach(el => el.classList.add('in'));
  }

  /* ---------- Animated counters ---------- */
  const counters = $$('[data-count]');
  const runCounter = (el) => {
    const target = parseFloat(el.dataset.count);
    const suffix = el.dataset.suffix || '';
    if (reduceMotion) { el.textContent = target + suffix; return; }
    const dur = 1600; const t0 = performance.now();
    const step = (t) => {
      const p = Math.min((t - t0) / dur, 1);
      const eased = 1 - Math.pow(1 - p, 3);
      el.textContent = Math.round(target * eased) + suffix;
      if (p < 1) requestAnimationFrame(step);
    };
    requestAnimationFrame(step);
  };
  if ('IntersectionObserver' in window) {
    const countObs = new IntersectionObserver((entries) => {
      entries.forEach(en => { if (en.isIntersecting) { runCounter(en.target); countObs.unobserve(en.target); } });
    }, { threshold: 0.5 });
    counters.forEach(el => countObs.observe(el));
  } else counters.forEach(runCounter);

  /* ---------- Portfolio filter ---------- */
  $$('.filters').forEach(bar => {
    const scope = bar.parentElement;
    const btns = $$('.filter-btn', bar);
    btns.forEach(btn => btn.addEventListener('click', () => {
      btns.forEach(b => { b.classList.toggle('active', b === btn); b.setAttribute('aria-pressed', String(b === btn)); });
      const f = btn.dataset.filter;
      $$('.project', scope).forEach(card => {
        const show = f === 'all' || card.dataset.cat === f;
        card.classList.add('in');
        card.classList.toggle('hide', !show);
      });
    }));
  });

  /* ---------- Case-study modal ---------- */
  const modal = $('#case-modal');
  let lastFocus = null;
  const openModal = (card) => {
    if (!modal) return;
    lastFocus = $(".project-open", card) || card;
    $('.thumb', modal).className = 'thumb ' + card.dataset.thumb;
    $('#case-title', modal).textContent = card.dataset.title;
    $('#case-tag', modal).textContent = card.dataset.label;
    $('#case-problem', modal).textContent = card.dataset.problem;
    $('#case-solution', modal).textContent = card.dataset.solution;
    $('#case-result', modal).textContent = card.dataset.result;
    $('#case-stack', modal).innerHTML = (card.dataset.stack || '').split(',').map(s => '<span class="tag">' + s.trim().replace(/[&<>"']/g, '') + '</span>').join(' ');
    modal.classList.add('open'); modal.setAttribute('aria-hidden', 'false');
    document.body.style.overflow = 'hidden';
    $('.modal-close', modal).focus();
  };
  const closeModal = () => {
    if (!modal) return;
    modal.classList.remove('open'); modal.setAttribute('aria-hidden', 'true');
    document.body.style.overflow = '';
    if (lastFocus) lastFocus.focus();
  };
  $$('.project[data-title]').forEach(card => {
    card.addEventListener('click', () => openModal(card));

  });
  if (modal) {
    $('.modal-close', modal).addEventListener('click', closeModal);
    modal.addEventListener('click', e => { if (e.target === modal) closeModal(); });
    document.addEventListener('keydown', e => { if (e.key === 'Escape' && modal.classList.contains('open')) closeModal(); });
  }

  /* ---------- Testimonials carousel (native scroll-snap) ---------- */
  $$('.carousel').forEach(car => {
    const track = $('.carousel-track', car);
    const slides = $$('.testimonial', track);
    const dotsWrap = $('.dots', car);
    const prev = $('.car-prev', car), next = $('.car-next', car);
    const perView = () => Math.max(1, Math.round(track.clientWidth / (slides[0].getBoundingClientRect().width || 1)));
    const pages = () => Math.max(1, slides.length - perView() + 1);
    let idx = 0, timer = null;
    const buildDots = () => {
      dotsWrap.innerHTML = '';
      for (let i = 0; i < pages(); i++) {
        const b = document.createElement('button');
        b.type = 'button'; b.setAttribute('aria-label', 'Go to testimonial ' + (i + 1));
        b.addEventListener('click', () => { go(i); restart(); });
        dotsWrap.appendChild(b);
      }
      mark();
    };
    const mark = () => $$('button', dotsWrap).forEach((d, i) => { d.classList.toggle('active', i === idx); d.setAttribute('aria-current', i === idx ? 'true' : 'false'); });
    const go = (i) => {
      const n = pages();
      idx = (i + n) % n;
      track.scrollTo({ left: slides[idx].offsetLeft - track.offsetLeft, behavior: reduceMotion ? 'auto' : 'smooth' });
      mark();
    };
    let st;
    track.addEventListener('scroll', () => {
      clearTimeout(st);
      st = setTimeout(() => {
        const w = slides[0].getBoundingClientRect().width + 21;
        idx = Math.min(pages() - 1, Math.round(track.scrollLeft / w));
        mark();
      }, 80);
    }, { passive: true });
    const start = () => { if (!reduceMotion) timer = setInterval(() => go(idx + 1), 5000); };
    const stop = () => clearInterval(timer);
    const restart = () => { stop(); start(); };
    prev && prev.addEventListener('click', () => { go(idx - 1); restart(); });
    next && next.addEventListener('click', () => { go(idx + 1); restart(); });
    car.addEventListener('mouseenter', stop); car.addEventListener('mouseleave', start);
    car.addEventListener('focusin', stop); car.addEventListener('focusout', start);
    track.addEventListener('keydown', e => {
      if (e.key === 'ArrowRight') { e.preventDefault(); go(idx + 1); restart(); }
      if (e.key === 'ArrowLeft') { e.preventDefault(); go(idx - 1); restart(); }
    });
    let rt; window.addEventListener('resize', () => { clearTimeout(rt); rt = setTimeout(buildDots, 150); });
    buildDots(); start();
  });

  /* ---------- Pricing toggle (one-time / monthly) ---------- */
  $$('.billing-toggle').forEach(tg => {
    const btns = $$('button', tg);
    btns.forEach(b => b.addEventListener('click', () => {
      btns.forEach(x => { x.classList.toggle('active', x === b); x.setAttribute('aria-pressed', String(x === b)); });
      const mode = b.dataset.mode;
      $$('[data-onetime]').forEach(el => { el.textContent = mode === 'monthly' ? el.dataset.monthly : el.dataset.onetime; });
      $$('[data-per]').forEach(el => { el.textContent = mode === 'monthly' ? '/ month' : 'one-time'; });
      $$('.from').forEach(el => { el.textContent = mode === 'monthly' ? '' : 'from'; });
    }));
  });

  /* ---------- Toast ---------- */
  const toast = $('#toast');
  let toastTimer;
  const showToast = (title, msg, isErr) => {
    if (!toast) return;
    $('strong', toast).textContent = title;
    $('p', toast).textContent = msg;
    toast.classList.toggle('err', !!isErr);
    toast.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => toast.classList.remove('show'), 5500);
  };

  /* ---------- Contact form validation ---------- */
  const rules = {
    name: v => v.trim().length >= 2 || 'Please enter your full name.',
    email: v => /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(v.trim()) || 'Please enter a valid email address.',
    phone: v => v.trim() === '' || /^[+()\d\s-]{7,20}$/.test(v.trim()) || 'Please enter a valid phone number.',
    service: v => v !== '' || 'Please choose a service.',
    budget: v => v !== '' || 'Please choose a budget range.',
    message: v => v.trim().length >= 20 || 'Tell us a little more (at least 20 characters).',
    consent: (v, el) => el.checked || 'Please accept the privacy policy to continue.'
  };
  const validate = (el) => {
    const rule = rules[el.name];
    if (!rule) return true;
    const res = rule(el.value, el);
    const field = el.closest('.field') || el.closest('.consent-wrap');
    const err = field && $('.error', field);
    const ok = res === true;
    if (field) { field.classList.toggle('invalid', !ok); field.classList.toggle('valid', ok && el.type !== 'checkbox'); }
    if (err) err.textContent = ok ? '' : res;
    el.setAttribute('aria-invalid', String(!ok));
    return ok;
  };
  $$('form.contact-form').forEach(form => {
    const inputs = $$('input, select, textarea', form).filter(el => rules[el.name]);
    inputs.forEach(el => {
      el.addEventListener('blur', () => { if (el.value || el.type === 'checkbox') validate(el); });
      el.addEventListener('input', () => { if ((el.closest('.field, .consent-wrap') || {}).classList?.contains('invalid')) validate(el); });
      el.addEventListener('change', () => validate(el));
    });
    form.addEventListener('submit', async (e) => {
      e.preventDefault();
      const results = inputs.map(validate);
      if (results.includes(false)) {
        const firstBad = inputs[results.indexOf(false)];
        firstBad.focus();
        showToast('Please check the form', 'A few fields need your attention.', true);
        return;
      }
      const btn = $('button[type="submit"]', form);
      btn.classList.add('loading'); btn.disabled = true;
      try {
        const data = new FormData(form);
        const leadParams = { form_name: 'contact', service: data.get('service') || '', budget: data.get('budget') || '' };
        if (CFG.formEndpoint) {
          // Endpoint comes from site.config.json -> formEndpoint (e.g. Formspree)
          const res = await fetch(CFG.formEndpoint, { method: 'POST', body: data, headers: { Accept: 'application/json' } });
          if (!res.ok) throw new Error('Request failed');
          track('generate_lead', leadParams);
          showToast('Message sent!', 'Thank you. A founder will reply within one business day.');
        } else {
          await new Promise(r => setTimeout(r, 900)); // demo mode: no endpoint configured
          showToast('Form check passed', 'Demo mode: this form is not connected yet, so nothing was sent. Add formEndpoint in site.config.json.');
        }
        form.reset();
        $$('.field, .consent-wrap', form).forEach(f => f.classList.remove('valid', 'invalid'));
      } catch (err) {
        showToast('Something went wrong', 'Please try again or email us directly.', true);
      } finally {
        btn.classList.remove('loading'); btn.disabled = false;
      }
    });
  });

  /* ---------- Newsletter ---------- */
  $$('.newsletter').forEach(f => f.addEventListener('submit', e => {
    e.preventDefault();
    const input = $('input', f), msg = f.parentElement.querySelector('.nl-msg');
    const ok = /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(input.value.trim());
    if (msg) { msg.style.color = ok ? '#6EE7B7' : '#FCA5A5'; msg.textContent = ok ? 'Thanks! You are on the list (demo).' : 'Please enter a valid email.'; }
    if (ok) { input.value = ''; track('sign_up', { method: 'newsletter' }); }
  }));

  /* ---------- Active link in sticky section navs / TOC ---------- */
  const spyNavs = $$('[data-spy]');
  if (spyNavs.length && 'IntersectionObserver' in window) {
    spyNavs.forEach(nav => {
      const links = $$('a[href^="#"]', nav);
      const targets = links.map(a => document.getElementById(a.getAttribute('href').slice(1))).filter(Boolean);
      const spyObs = new IntersectionObserver(entries => {
        entries.forEach(en => {
          if (en.isIntersecting) {
            links.forEach(a => a.classList.toggle('active', a.getAttribute('href') === '#' + en.target.id));
            const act = links.find(a => a.classList.contains('active'));
            const sc = act && act.closest('.scroll');
            if (sc) sc.scrollTo({ left: act.offsetLeft - 21, behavior: 'smooth' });
          }
        });
      }, { rootMargin: '-30% 0px -60% 0px' });
      targets.forEach(t => spyObs.observe(t));
    });
  }

  /* ---------- Footer year ---------- */
  $$('[data-year]').forEach(el => { el.textContent = new Date().getFullYear(); });
})();
