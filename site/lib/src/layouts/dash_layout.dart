// Copyright (c) 2025, the Dart project authors. Please see the AUTHORS file
// for details. All rights reserved. Use of this source code is governed by a
// BSD-style license that can be found in the LICENSE file.

import 'dart:convert';

import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:jaspr_content/jaspr_content.dart';
import 'package:site_shared/server_util.dart';

import '../components/layout/banner.dart';
import '../components/layout/footer.dart';
import '../components/layout/header.dart';
import '../components/layout/sidenav.dart';
import '../models/sidenav_model.dart';
import '../pages/markdown.dart';
import '../util.dart';

/// The base Jaspr Content layout for wrapping site content.
abstract class DashLayout extends PageLayoutBase {
  const DashLayout();

  @override
  String get name;

  List<String> get defaultBodyClasses => [];

  String get defaultSidenav => 'default';

  /// Font stylesheets this layout needs in addition to the shared site fonts.
  List<String> get additionalFontStylesheetUrls => const [];

  /// Returns page-specific URLs to eagerly speculate on, in addition to
  /// the document-level rules that match all internal links.
  ///
  /// Override in subclasses to provide page-specific URLs for
  /// eager prerendering and prefetching.
  ({Set<String> prerender, Set<String> prefetch}) speculationUrls(Page page) =>
      const (prerender: {}, prefetch: {});

  @override
  @mustCallSuper
  // ignore: must_call_super
  Iterable<Component> buildHead(Page page) {
    final pageData = page.data.page;
    final siteData = page.data.site;
    final siteUrl = siteData['url'];
    if (siteUrl is! String) {
      throw Exception('Site URL not configured in site data.');
    }
    final siteBaseUrl = Uri.parse(siteUrl);

    final pageTitle = (pageData['title'] ?? siteData['title']) as String;
    final pageDescription = pageData['description'] as String?;
    final pageImage = pageData['image'] as String?;
    final socialImage = pageData['socialImage'] as String? ?? pageImage;

    final titleBase = pageData['titleBase'] ?? siteData['titleBase'];
    final windowTitle = titleBase != null
        ? '$pageTitle | $titleBase'
        : pageTitle;

    final noIndexValue = pageData['noindex'];
    final noIndex = noIndexValue == true || noIndexValue == 'true';
    final pageUrl = _absoluteUrl(siteBaseUrl, page.url);
    final canonicalUrl = switch (pageData['canonical']) {
      false || 'false' => null,
      final String url when url.trim().isNotEmpty => _absoluteUrl(
        siteBaseUrl,
        url.trim(),
      ),
      _ => noIndex ? null : pageUrl,
    };
    final socialPageUrl = canonicalUrl ?? pageUrl;
    final socialImageUrl = _absoluteUrl(
      siteBaseUrl,
      socialImage ?? '/assets/img/logo/dart-logo-for-shares.png',
    );

    return [
      // dart.cn
      const meta(httpEquiv: 'Content-Language', content: 'zh-cmn-Hans'),

      Component.element(tag: 'title', children: [Component.text(windowTitle)]),
      meta(name: 'description', content: pageDescription),

      if (noIndex) const meta(name: 'robots', content: 'noindex'),
      if (canonicalUrl case final canonicalUrl?)
        link(rel: 'canonical', href: canonicalUrl),
      if (canonicalMarkdownOutput.routeForPage(page) case final markdownRoute?)
        link(
          rel: 'alternate',
          type: 'text/markdown',
          href: markdownRoute,
          attributes: const {'title': 'Markdown'},
        ),
      if (pageData['alternateJson'] case final String alternateJson
          when alternateJson.trim().isNotEmpty)
        link(
          rel: 'alternate',
          type: 'application/json',
          href: alternateJson.trim(),
          attributes: const {'title': 'JSON'},
        ),
      if (pageData['redirectTo'] case final String redirectTo
          when redirectTo.isNotEmpty)
        RawText('<script>window.location.replace("$redirectTo");</script>'),
      const link(
        rel: 'icon',
        href: '/assets/img/logo/dart-64.png',
        attributes: {'sizes': '64x64'},
      ),
      const link(
        rel: 'apple-touch-icon',
        href: '/assets/img/touch-icon-iphone.png',
      ),
      const link(
        rel: 'apple-touch-icon',
        href: '/assets/img/touch-icon-ipad.png',
        attributes: {'sizes': '152x152'},
      ),
      const link(
        rel: 'apple-touch-icon',
        href: '/assets/img/touch-icon-iphone-retina.png',
        attributes: {'sizes': '180x180'},
      ),
      const link(
        rel: 'apple-touch-icon',
        href: '/assets/img/touch-icon-ipad-retina.png',
        attributes: {'sizes': '167x167'},
      ),
      const link(
        rel: 'describedby',
        type: 'text/plain',
        href: '/llms.txt',
      ),

      meta(
        name: 'twitter:card',
        content: socialImage != null ? 'summary_large_image' : 'summary',
      ),
      const meta(name: 'twitter:site', content: '@dart_lang'),
      meta(name: 'twitter:title', content: pageTitle),
      if (pageDescription case final String desc)
        meta(name: 'twitter:description', content: desc),
      if (socialImage != null)
        meta(name: 'twitter:image', content: socialImageUrl),

      meta(attributes: {'property': 'og:title', 'content': pageTitle}),
      if (pageDescription case final String desc)
        meta(attributes: {'property': 'og:description', 'content': desc}),
      meta(
        attributes: {
          'property': 'og:url',
          'content': socialPageUrl,
        },
      ),
      meta(
        attributes: {
          'property': 'og:image',
          'content': socialImageUrl,
        },
      ),

      // Preload font and other script sources.
      const link(rel: 'preconnect', href: 'https://fonts.googleapis.cn'),
      const link(
        rel: 'preconnect',
        href: 'https://fonts.gstatic.cn',
        attributes: {'crossorigin': ''},
      ),
      const link(rel: 'preconnect', href: 'https://www.gstatic.cn'),

      // Set up site fonts and icons.
      const link(
        rel: 'stylesheet',

        /// docs.flutter.cn
        ///
        /// 'https://fonts.googleapis.com/css2?'
        /// 'family=Google+Sans+Flex:opsz,wght@6..72,400..700'
        /// '&family=Google+Sans+Code:ital,wght@0,400..700;1,400..700'
        /// '&display=swap'
        href: '/assets/fonts/google-sans-flex/fonts.css',
      ),
      for (final url in additionalFontStylesheetUrls)
        link(rel: 'stylesheet', href: url),
      const link(
        rel: 'stylesheet',
        // href:
        //     'https://fonts.googleapis.com/css2?'
        //     'family=Material+Symbols+Outlined:opsz,wght,FILL,GRAD@'
        //     '24,400,0..1,0'
        //     '&display=block',
        href: '/assets/fonts/material-symbols-outlined/fonts.css',
      ),

      // Load the managed cookie banner styles before our theme overrides.
      // const link(
      //   rel: 'stylesheet',
      //   href:
      //       'https://www.gstatic.cn/glue/cookienotificationbar/'
      //       'cookienotificationbar.min.css',
      // ),
      link(
        rel: 'stylesheet',
        href: cacheBustedBuildAssetUrl('/assets/css/main.css'),
      ),
      // The upstream cookie script manages
      // regional visibility and dismissal persistence.
      // const script(
      //   src:
      //       'https://www.gstatic.cn/glue/cookienotificationbar/'
      //       'cookienotificationbar.min.js',
      //   attributes: {
      //     'defer': '',
      //     'data-glue-cookie-notification-bar-category': '2B',
      //     'data-glue-cookie-notification-bar-site-id': 'dart.dev',
      //   },
      // ),

      if (pageData['js'] case final List<Object?> jsList)
        for (final js in jsList)
          if (js case {'url': final String jsUrl, 'defer': final Object? defer})
            script(
              src: jsUrl,
              attributes: {if (defer == 'true' || defer == true) 'defer': ''},
            ),
      const script(
        src: 'https://files.flutter-io.cn/static/deps/lite-youtube/1.8.1/lite-youtube.js',
        attributes: {
          'type': 'module',
          'integrity': 'sha256-dSKwIYLvKdlkLGLp9ZRLJilBuGFSM5beizYOSvK1LeQ=',
          'crossorigin': 'anonymous',
          'referrerpolicy': 'no-referrer',
        },
      ),

      // Set up tag manager and analytics.
      // ...

      // dart.cn - Global site tag (gtag.js) - Google Analytics
      const RawText('''
<script async src="https://www.googletagmanager.com/gtag/js?id=G-28P0PYCRZ9"></script>
<script>
  window.dataLayer = window.dataLayer || [];
  function gtag(){dataLayer.push(arguments);}
  gtag('js', new Date());
  gtag('config', 'G-28P0PYCRZ9');
</script>
'''),
      // dart.cn
      const RawText('''
<script
  async
  src="https://c.getopen.so/oa.js"
  data-key="oa_pk_jcYOgIjg30Jl3_X7_TlPEW5Jp1a5KThU"
  data-collector="https://c.getopen.so"
></script>
'''),
      // Add speculation rules and prefetch fallback links for
      // URLs provided by subclass overrides of speculationUrls.
      ..._buildSpeculationRulesHead(page),
    ];
  }

  @override
  Component buildBody(Page page, Component child) {
    final pageData = page.data.page;
    final bodyClass = pageData['bodyClass'] as String?;
    final pageUrl = page.url.startsWith('/') ? page.url : '/${page.url}';

    final sidenav = page.data['sidenav'] as Map<String, Object?>?;
    final pageSidenavKey = pageData['sidenav'] as String? ?? defaultSidenav;
    final sideNavEntries = navEntriesFromData(
      sidenav?[pageSidenavKey] as List<Object?>?,
    );

    final obsolete = pageData['obsolete'] == true;

    return Component.fragment(
      [
        const Document.html(
          attributes: {
            'lang': 'zh-cmn-Hans',
            'dir': 'ltr',
          },
        ),
        Document.body(
          attributes: {
            'class': [?bodyClass, ...defaultBodyClasses].toClasses,
          },
        ),
        // The theme setting logic should remain before other scripts to
        // avoid a flash of the initial theme on load.
        const RawText('''
<script>
const prefersDarkMode = window.matchMedia('(prefers-color-scheme: dark)');

const storedTheme = window.localStorage.getItem('theme') ?? 'light-mode';
if (storedTheme === 'auto-mode') {
  document.body.classList.add(
      'auto-mode',
      prefersDarkMode.matches ? 'dark-mode' : 'light-mode',
  );
} else {
  document.body.classList.add(storedTheme);
}
</script>
      '''),
        //         const RawText('''
        // <noscript><iframe src="https://www.googletagmanager.com/ns.html?id=GTM-5VSZM5J" height="0" width="0" style="display:none;visibility:hidden"></iframe></noscript>
        // '''),
        const a(
          id: 'skip-to-main',
          classes: 'filled-button',
          href: '#site-content-title',
          attributes: {'tabindex': '1'},
          [.text('跳转至正文')],
        ),
        const DashHeader(),
        div(id: 'site-below-header', [
          div(id: 'site-main-row', [
            DashSideNav(
              navEntries: sideNavEntries,
              currentPageUrl: pageUrl,
            ),
            main_(
              id: 'page-content',
              classes: [
                if (pageData['focusedLayout'] == true) 'focused',
              ].toClasses,
              [child],
            ),
            if (obsolete)
              const div(id: 'obsolete-banner', [
                div(classes: 'text-center', [
                  .text('本页面的部分内容可能已经过时。'),
                ]),
              ]),
          ]),
          const DashFooter(),
        ]),
      ],
    );
  }

  Component? buildBanner(Page page) {
    final showBanner =
        (page.data.page['showBanner'] as bool?) ??
        (page.data.site['showBanner'] as bool?) ??
        false;
    if (showBanner) {
      if (page.data['banner'] case final Map<String, Object?> bannerData) {
        return DashBanner(BannerContent.fromMap(bannerData));
      }
    }

    return null;
  }

  /// Builds the speculation rules `<script>` and `<link rel="prefetch">`
  /// fallback tags for the given [page].
  ///
  /// Includes page-specific list rules from [speculationUrls] and
  /// document rules that prefetch internal links on hover (`moderate`)
  /// and prerender them on click (`conservative`).
  ///
  /// Add the `no-prerender` class to a link to
  /// exclude it from document-level prerendering.
  List<Component> _buildSpeculationRulesHead(Page page) {
    final (:prerender, :prefetch) = speculationUrls(page);

    // Exclude prerendered URLs from the prefetch list since
    // prerendering is a superset of prefetching.
    final prefetchOnly = prefetch.difference(prerender);

    // Document rules to match same-origin links across the page.
    const internalLink = {'href_matches': '/*'};
    const notNoPrerender = {
      'not': {'selector_matches': '.no-prerender'},
    };

    final rules = jsonEncode({
      'prefetch': [
        // Prefetch internal links on hover.
        {
          'where': internalLink,
          'eagerness': 'moderate',
        },
        // Prefetch specific URLs from the page eagerly.
        if (prefetchOnly.isNotEmpty)
          {
            'urls': [...prefetchOnly],
          },
      ],
      'prerender': [
        // Prerender internal links on click,
        // unless the link has the 'no-prerender' class.
        {
          'where': {
            'and': [internalLink, notNoPrerender],
          },
          'eagerness': 'conservative',
        },
        // Prerender specific URLs from the page eagerly.
        if (prerender.isNotEmpty)
          {
            'urls': [...prerender],
            'eagerness': 'eager',
          },
      ],
    });

    return [
      RawText('<script type="speculationrules">$rules</script>'),
      // Fall back to prefetch link tags for browsers without
      // Speculation Rules API support.
      for (final url in {...prerender, ...prefetch})
        link(rel: 'prefetch', href: url),
    ];
  }
}

/// Resolves [url] against [siteBaseUrl] to produce an absolute URL.
///
/// If [url] already has a scheme, it's returned unchanged.
String _absoluteUrl(Uri siteBaseUrl, String url) =>
    Uri.parse(url).hasScheme ? url : siteBaseUrl.resolve(url).toString();
