// ============================================================
// LEGAL URLS — public, non-sensitive plaintext links
// ============================================================
// The Privacy / Support buttons in the native game menu open these
// URLs.  Reviewers grep for them, so they must ship as plaintext and
// must resolve to public pages that match the Play Console listing.
// ============================================================

/// Landing page for the app on the public web.
const String kSiteHome = 'https://roostersprint.com';

/// Privacy Policy shown from the game menu.  Must exactly match the URL
/// declared in the Play Console app details.
const String kPrivacyPolicyUrl =
    'https://roostersprint.com/privacy-policy.html';

/// Support / contact page.  Required by Play Console policies (2024+).
const String kSupportUrl = 'https://roostersprint.com/support.html';
