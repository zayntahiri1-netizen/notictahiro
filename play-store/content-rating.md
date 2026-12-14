# Content Rating & Target Audience — AS SET IN PLAY CONSOLE

Version: **1.12.0** · verified against Play Console on **28 Nov 2026**

> ⚠️ This file used to say "Recommended: 13+" and "not designed for children
> under 13." Both were guesses written before the questionnaire was filled
> in, and they did not match the Console. A stale file here is worse than no
> file: it was read as if it described the live app, and a compliance gap
> was reported from it that did not exist. Everything below is copied from
> the Console, not recommended to it.

## Content rating — actual, as assigned

Category declared: **All other app types** → *An app that displays or
promotes online content*.

| Region | Authority | Rating |
|---|---|---|
| Brazil | ClassInd | All ages |
| North America | ESRB | Everyone |
| Europe | PEGI | PEGI 3 |
| Germany | USK | USK: All ages |
| Rest of world | IARC Generic | Rated 3+ |
| Russia | Google Play | Rated 3+ |
| South Korea | Google Play | Rated 3+ |

Content descriptors: **none** in any region.

**The rating is 3+, not 13+.** This has a consequence that is easy to miss:
Google requires that "ads and their associated offers ... must be
appropriate for your app's content rating." A 3+ app may not serve ads
rated above general audiences, so the AdMob cap must be **G**
(`AD_CONTENT_RATING` in `src/utils/ageSignals.ts`, and Blocking controls →
Manage ad content rating in the AdMob dashboard — both, because only the
dashboard applies to builds that predate 1.12.0).

If the IARC questionnaire is ever re-answered and yields a higher rating,
raise the cap to match — never above.

## Target audience — actual, as selected

Set on **14 Nov 2026**: **13–15, 16–17, 18 and over**.

No under-13 bracket is selected, so **Google Play's Families Policy does
not apply**: no Families Self-Certified Ads SDK requirement, and no
`tagForChildDirectedTreatment`.

But minors *are* a declared audience, and Google's own guidance says of
both teen brackets that "this age group may be considered to include
children in some locales," and that developers "must consider if they would
be considered children under their local laws." The age of consent under
GDPR is 16 in most EEA member states. That is why `tagForUnderAgeOfConsent`
is now derived from the Play age signal instead of being hardcoded to
`false` — see `deriveUnderAgeOfConsent` in `src/utils/ageSignals.ts`.

## Questionnaire answers on file

- Violence: No
- Sexual content: No
- Profanity: No
- Controlled substances: No
- Gambling: No
- **Contains ads: YES** — AdMob banner, interstitial and app-open ads ship
  in every release. The Play Console "Ads" declaration must be **Yes**; a
  mismatch is a direct rejection reason.
- User-generated content: Yes — private notes only, no publishing
- Online interaction: No public social feed
- Location sharing: No
- Digital purchases: No

## Financial features declaration

**"My app doesn't provide any financial features."**

Every developer must complete this form even with nothing to declare. None
of its categories fits this app: the debt, transaction and budget screens
are a local notebook of numbers the user types. There is no account
linking, no payment, no money transfer, no credit data, no advisory
service, no insurance.

One edge worth re-checking if the product changes: the policy's definition
covers "the management or investment of money ... including personalized
advice." The AI assistant can be asked about the user's own finance notes.
As a general assistant over the user's own content that is not a financial
advisory service — but if an AI feature is ever *marketed* as financial
advice, "Financial advice" under Support services starts to apply.

## If the product changes

Re-answer the questionnaire if a release adds public sharing or
collaboration, publishing of AI-generated content, purchases, or location
features. Re-check the target audience if the app is ever aimed at under-13
users, which would bring the whole Families Policy into scope.
