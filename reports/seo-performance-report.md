# Trivaro Technologies: technical SEO and performance report

Date: 9 December 2026. Build: `site/` (20 HTML pages, 19 in the sitemap).

This report lists only tests that were actually run. Anything that could not be run here is marked **NOT RUN** and has step-by-step instructions below. No score in this file is estimated or invented.

---

## 1. Tests performed and results

| Check | Tool | Result |
|---|---|---|
| HTML validity, all 20 pages | W3C Nu HTML Checker (validator.w3.org/nu, JSON API, v26.12.8) | **0 errors, 0 warnings on every page** (after fixes; raw output in `reports/w3c/`) |
| One H1 per page, no skipped heading levels | `build.ps1` checker | Pass, 20/20 |
| Title 50–60 chars, description 140–160 chars, no duplicates | `build.ps1` checker plus a browser re-check | Pass, 20/20 (titles 50–60, descriptions 140–155) |
| Canonical is absolute, self-referencing and matches the sitemap | Browser check of all 19 sitemap URLs | Pass |
| Internal links and anchors resolve, no generic link text, every img has alt | `build.ps1` checker | Pass (0 problems) |
| JSON-LD parses, every `@id` reference resolves | `build.ps1` checker plus `JSON.parse` in the browser on 19 pages | Pass |
| FAQPage schema matches the visible FAQ text | The builder generates the schema *from* the visible `<details>` markup, so the two cannot drift | By construction: 8 service pages, Pricing and FAQ (14 Q&As) |
| Old URL redirects | curl against the local server | `/about.html` → 301 `/about/`; `/process/` → 301 `/how-we-work/`; `/about` → 301 `/about/`; `/index.html` → 301 `/` |
| Unknown URL returns a real 404 status | fetch `/no-such-page/` | **404** status, with the custom 404 page (noindex) |
| `robots.txt`, `sitemap.xml` | fetch | 200; the sitemap lists 19 indexable URLs; the 404 page is excluded |
| Mobile layout at 375 px | Built-in browser | No horizontal overflow; menu opens and closes; portfolio modal opens, closes on Esc and returns focus |
| Console errors | Built-in browser | None seen during QA |

### Local lab timings (built-in browser, localhost, warm cache)

These are **not** Lighthouse or PageSpeed scores. They come from the browser's Performance APIs, on localhost with no network latency.

| Metric | Desktop | Mobile viewport (375 px) | Notes |
|---|---|---|---|
| TTFB | 27 ms | — | Local server, so this says nothing about production hosting |
| First Contentful Paint | 112 ms | 196 ms | |
| **LCP** | **not reported** | **not reported** | The embedded browser pane emitted no `largest-contentful-paint` entries, so LCP is unmeasured. Use PSI or Lighthouse (below). The hero LCP element is text (the H1), with no hero image. |
| **CLS** | **0.0000** | **0.0000** | Measured with a buffered `layout-shift` observer |
| **INP** (proxy) | — | No interaction over 16 ms | A real click on the mobile menu produced no Event Timing entries above the 16 ms threshold. A single interaction is not a real INP value. |
| Long tasks during load | 0 | 0 | One long-animation-frame of 68 ms at load |
| DOM size (home) | 668 elements | | Well under the 1,400 Lighthouse flags |
| Page weight (home, gzip) | HTML 14 KB; CSS 11.7 KB (59 KB raw); JS 5.7 KB (17 KB raw) | | Plus the Switzer webfont (Fontshare) |

### NOT RUN (could not be run in this environment)

| Tool | Why | What to do |
|---|---|---|
| **PageSpeed Insights** (desktop and mobile) | The site isn't deployed to a public URL; PSI can't reach localhost | Steps in section 4 |
| **Lighthouse** (desktop and mobile) | No Node.js/Chrome DevTools Lighthouse runner available on this machine | Steps in section 4 |
| **Google Rich Results Test** | Needs a public URL or pasted code; not run | Steps in section 4 |
| **Schema.org validator** | Not run | Steps in section 4 |
| **Google Search Console / Bing Webmaster Tools** | Needs domain ownership; the site isn't verified or indexed | Steps in section 5 |
| **Field data (CrUX)** | Only exists once real Chrome users visit the live site | Appears in PSI and Search Console after launch, once traffic is enough |

---

## 2. Lab data vs field data

- **Lab data** (Lighthouse, PSI's "Diagnose performance issues" section, and the local timings above) comes from one simulated load on a fixed device and network profile. It's repeatable, so it's good for debugging and comparing builds. Lighthouse can't measure INP because nobody interacts with the page; it reports Total Blocking Time as a stand-in.
- **Field data** (PSI's "Discover what your real users are experiencing" section, Search Console's Core Web Vitals report, CrUX) is the 75th percentile of real Chrome visits over the last 28 days. **This is what Google uses for the page experience signal.** A new site has no field data until it gets enough traffic, and PSI will say "no data" until then. That is normal.
- The targets in the brief (LCP ≤ 2.5 s, INP ≤ 200 ms, CLS ≤ 0.1) are field thresholds. A Lighthouse score of 95+ is a lab target. Hitting one does not guarantee the other.
- No score or ranking outcome is guaranteed. Good Core Web Vitals and valid schema make a page *eligible*; Google decides whether to show rich results and how to rank.

---

## 3. Issues found and fixed in this pass

1. **W3C: illegal `[` in the Fontshare URL** (2 errors on every page). Fixed by encoding it as `f%5B%5D=`. Fontshare still returns 200 `text/css`.
2. **W3C: `role="button"` on `<article>` with an `<h3>` inside** (12 errors on Home and Portfolio). Each card is now a plain `<article>`. Its heading holds a real `<button aria-haspopup="dialog">`, and a stretched `::after` keeps the whole card clickable. Keyboard focus shows on the card. The modal returns focus to the button.
3. **W3C: an empty `<h3>` in the case-study modal.** It now has default text that JavaScript replaces.
4. **W3C: `<article>`/`<section>` without headings** on Privacy and Terms. Changed to `<div>`.
5. **Privacy title was 49 characters.** It is now "Privacy Policy | How Trivaro Technologies Uses Your Data" (56).
6. **404 description was too short** (117 characters). It is now 150.
7. **Build checker false positive** on an example image path inside an HTML comment. Comments are now stripped before link checks.

Fixed earlier in this SEO pass (summary):
- Clean folder URLs with 301s from the old `.html` URLs.
- One H1 per page and a fixed heading hierarchy.
- 8 unique service pages instead of one combined page.
- An @id-linked schema graph generated from one config file.
- FAQ schema generated from the visible FAQ markup.
- Removed manual FAQ JSON-LD that duplicated content.
- Removed social links that pointed to `#`.
- Descriptive anchor text.
- A real 404 status.
- robots.txt and sitemap.xml generated from the page list.
- Staging mode (noindex everywhere, plus robots.txt Disallow).
- Consent-gated GA4/GTM with no hardcoded IDs.
- Conversion events.
- Favicon, app icons, web manifest and a 1200×630 OG image.
- Long-cache headers with hashed CSS/JS URLs.

---

## 4. Remaining issues and launch blockers (you need to act)

**Content that must be real before launch.** None of it is in structured data, but it is visible on the page.
- Hero stats ("50+ projects delivered", "98% client satisfaction", "24/7 support").
- Portfolio case-study results (for example "Onboarding time dropped 62%", "4.7 Play Store rating").
- Client logo names.
- Testimonials. They're labelled as samples and have no Review/AggregateRating schema.
- The founders' names and bios.

Replace each with verified facts or remove it. Publishing invented results can mislead customers and breaks Google's spam and site-reputation policies.

**Contact details.** The phone, WhatsApp number (`+91 98765 43210`) and email are placeholders. Update them in the partials and in `site.config.json`, then set `contact.verified` to `true`.

**Domain.** `siteUrl` is `https://www.trivaro.tech`. Confirm this is the real domain, or change it and rebuild. Every canonical, OG URL, sitemap entry and schema `@id` comes from it.

**Legal.** The Privacy Policy and Terms are templates. Have them reviewed (for example against India's DPDP Act 2023 and the GDPR if you have EU visitors).

**Performance risks to watch in PSI:**
- *Webfont from Fontshare.* It is a third-party origin with its own CSS round-trip. It's preloaded asynchronously with `display=swap`, and no shift was measured locally. If PSI flags it, or LCP on mobile is slow, self-host the Switzer `.woff2` files (check the Fontshare licence first) and preload the 600 weight.
- *CSS is one 59 KB file* (11.7 KB gzipped). That's acceptable. If PSI reports "Reduce unused CSS", consider splitting page-specific sections.
- *No raster images yet.* When you add photos, follow the image guidance in `README.md`: AVIF/WebP, `srcset`, width and height, `loading="lazy"` below the fold only, and `fetchpriority="high"` on an above-the-fold hero image.

**Tracking.** GA4/GTM IDs, Search Console and Bing verification and the form endpoint are all empty, so nothing is tracked or sent yet. That is intentional until you add your own IDs.

---

## 5. Step-by-step: run the tests yourself

### A. PageSpeed Insights (lab and field)
1. Deploy `site/` to your host (see `README.md`).
2. Open https://pagespeed.web.dev/ and enter the live URL, for example `https://www.trivaro.tech/`.
3. Click **Analyze**. Read the **Mobile** tab first, then **Desktop**.
4. Record the following:
   - the field Core Web Vitals (LCP, INP, CLS). They may say "no data" for a new site.
   - the lab Performance, Accessibility, Best Practices and SEO scores.
   - the lab LCP, CLS and TBT.
5. Repeat for `/services/`, one service page, `/contact/` and `/portfolio/`.

### B. Lighthouse in Chrome (can run on localhost)
1. In PowerShell, in the project folder, run `.\serve.ps1 8080`, then open `http://localhost:8080/` in Chrome.
2. Open an **Incognito** window so extensions don't skew results. Press F12, open the **Lighthouse** tab, select **Navigation**, choose **Mobile**, tick all categories, and click **Analyze page load**.
3. Run it again with **Desktop**. Run each 3 times and use the median.
4. Lighthouse on localhost skips HTTPS and CDN effects. Treat PSI on the live site as the reference.

### C. Rich Results Test
1. Open https://search.google.com/test/rich-results.
2. Test these URLs: `/` (Organization), `/faq/`, `/pricing/` and one service page (FAQPage and BreadcrumbList).
3. Expect detected items for Breadcrumbs and FAQ. Google currently shows FAQ rich results only for a limited set of authoritative sites, so "valid but not shown" is expected. Organization isn't a "rich result" type in this tool. Check it in the Schema validator instead.

### D. Schema.org validator
1. Open https://validator.schema.org/ and paste each URL above, or paste the page HTML from `site/`.
2. Expect 0 errors. Check that the Service, WebPage and BreadcrumbList nodes reference `https://www.trivaro.tech/#organization`.

### E. W3C validator (already run, re-run after edits)
Open https://validator.w3.org/nu/ and choose **Check by address** (live site) or **File upload** (files in `site/`).

### F. Google Search Console
1. Go to https://search.google.com/search-console, click **Add property**, then choose **URL prefix** `https://www.trivaro.tech/` (or a **Domain** property via DNS TXT, which is recommended).
2. For the HTML-tag method, copy only the `content="..."` value into `verification.google` in `src/site.config.json`, rebuild, deploy, then click **Verify**.
3. Open **Sitemaps** and submit `sitemap.xml`.
4. Under **URL Inspection**, test `/`, then **Request indexing**. Do the same for the key service pages.
5. Watch the **Pages**, **Core Web Vitals** and **Enhancements** reports over the next weeks.

### G. Bing Webmaster Tools
1. Go to https://www.bing.com/webmasters. You can **Import from Google Search Console** after step F, or add the site manually.
2. To verify manually, put the meta value in `verification.bing`, rebuild and deploy.
3. Submit `https://www.trivaro.tech/sitemap.xml`.

### H. GA4 / GTM
1. Create a GA4 property and web stream, then copy the Measurement ID (`G-…`) into `analytics.ga4MeasurementId`, or put your GTM container ID into `gtmContainerId`.
2. Rebuild and deploy. Open the site, accept the cookie banner, then check **GA4 → Reports → Realtime** or **DebugView**.
3. In GA4, go to **Admin → Events** and mark `generate_lead`, `click_phone`, `click_whatsapp` and `click_email` as key events.

---

## 6. Live PageSpeed Insights run (10 December 2026)

Site: https://trivaro-technologies.onrender.com/ (Render). Mobile, Lighthouse 13.7, emulated Moto G Power, slow 4G.

**First run (before fixes):** Accessibility 90, Best Practices 100, SEO 100, Performance **not scored**.
- FCP 1.1 s, Speed Index 1.2 s, CLS 0.088.
- LCP and TBT reported **NO_LCP**.

**Root causes found and fixed:**
1. **NO_LCP.** The testimonial carousel used `scroll-snap-type: x mandatory` together with `scroll-behavior: smooth`. Stripped-down test pages showed that this combination stops Chrome from recording any LCP entry. Removing `scroll-behavior: smooth` from the CSS (the JS still scrolls smoothly) restores LCP. Local check afterwards: LCP was detected on every page tested (H1 element), with CLS 0.000.
2. **CLS 0.088.** The Switzer webfont loads late and resized the right-anchored "0.8s" hero card. The cards now have a fixed width.
3. **Contrast.** `--muted` changed from #94A3B8 (about 2.6:1 on white) to #556274 (about 6.2:1). This affects the client names, the sample notes, the pricing note and the footer tagline.
4. **Links relying on colour.** In-text links are now underlined.
5. **Touch targets.** The testimonial dots are now 24×24 px hit areas; the dots look the same.

**Not fixable without self-hosting the font:** Fontshare's 7-day cache on its font files ("Use efficient cache lifetimes", about 8 KiB).

6. **A second CLS source, found after fix 1 made LCP measurable.** The cyan hero background blob was positioned at `top: 40%` of the hero, so it moved when the webfont changed the hero's height (CLS 0.155). The hero blobs are now positioned with fixed `top` pixel offsets.

### Final PageSpeed Insights results (home page, 10 Dec 2026, after both deploys)

| | Performance | Accessibility | Best Practices | SEO | FCP | LCP | TBT | CLS | Speed Index |
|---|---|---|---|---|---|---|---|---|---|
| **Mobile** | **99** | **100** | **100** | **100** | 1.1 s | 1.1 s | 0 ms | 0.071 | 1.1 s |
| **Desktop** | **100** | **100** | **100** | **100** | 0.3 s | 0.3 s | 0 ms | 0.004 | 0.3 s |

These are **lab** results (one simulated load). **Field data** (real Chrome users, which Google uses for ranking signals) shows "No Data" until the site has enough traffic.

Remaining, all minor:
- Mobile CLS 0.071 from the Switzer font swap. It passes the 0.1 threshold; self-hosting the font with a metric-matched fallback would bring it close to 0.
- The render-blocking CSS costs about 100 ms (estimated).
- The Fontshare font files have a 7-day cache.

Only the home page was tested on PSI. Run the other key pages (`/services/`, a service page, `/contact/`) the same way.
