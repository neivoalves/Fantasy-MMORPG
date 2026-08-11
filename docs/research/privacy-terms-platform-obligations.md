# Privacy, terms, and desktop-platform obligations

**As of:** 2026-08-11
**Question:** What must be decided and implemented before a free public Fantasy Reset MMORPG operated from Frankfurt can accept accounts worldwide and distribute Windows 11 x86_64, macOS 14+ Universal 2, and Linux x86_64 builds through itch.io with itch.io payments disabled, separate no-benefit goodwill donations, and persistent progression from Closed Beta?

This is planning research, not legal advice. It identifies launch gates and questions for qualified German/EU and territory-specific counsel. Sources are current official statutes, regulators, and platform owners. Each conclusion is marked:

- **Law** — a binding statute, contract, or third-party license requirement on the stated assumptions.
- **Platform** — a distribution or operating-system requirement.
- **Recommendation** — a risk-based launch control, not asserted as a universal legal minimum.
- **Counsel** — a fact-sensitive conclusion that must be confirmed before launch.

## Executive verdict

**Do not launch with unrestricted “worldwide” access.** A Frankfurt establishment makes the operator subject to the GDPR for the processing carried out in that establishment regardless of each player's residence; offering the service abroad can additionally trigger local regimes. Brazil now applies the ECA Digital to technology services directed to or likely accessed by under-18s and requires reliable age assurance, including specific safeguards for electronic games with user communication. UK law can reach an overseas service offered to UK users, and the UK Children's Code expressly covers online games likely to be accessed by children. In the United States, a general-audience service acquires COPPA duties once it has actual knowledge that a player is under 13. These are examples, not an exhaustive world survey. ([GDPR Article 3](https://eur-lex.europa.eu/eli/reg/2016/679/art_3/oj), [Brazil ANPD: ECA Digital](https://www.gov.br/anpd/pt-br/assuntos/eca-digital/eca-digital-english), [ICO: who the UK GDPR applies to](https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/personal-information-what-is-it/who-does-the-uk-gdpr-apply-to/), [FTC COPPA guidance](https://www.ftc.gov/business-guidance/resources/complying-coppa-frequently-asked-questions)) **Law / Counsel**

The recommended MVP route is below. It is research input to a human-approved territory-and-age policy, not a decision that this note makes for the project:

1. Launch from a **maintained territory allowlist**, initially limited to jurisdictions cleared by counsel; geoblock Brazil and the UK unless their child-access rules are deliberately implemented and reviewed. Do not market the service as “worldwide” until a jurisdiction matrix, sanctions/export check, and recurring legal-change owner exist. **Recommendation / Counsel**
2. Choose one age model before account implementation. For the lowest-complexity MVP, make the service **18+**, use a neutral age screen, prevent known minors from registering, and document why access controls make child access unlikely. A words-only age clause is not enough where the game's presentation and actual audience make child use likely. If under-18s are admitted, build verified parental-authority, child notices, high-privacy defaults, moderation, and territory-specific age-assurance flows before launch. German adulthood begins at 18 and minors have limited capacity to contract; consent-dependent information-society processing has a separate GDPR child-consent rule. ([BGB sections 2, 106–108](https://www.gesetze-im-internet.de/englisch_bgb/englisch_bgb.html), [GDPR Article 8](https://eur-lex.europa.eu/eli/reg/2016/679/art_8/oj), [ICO Children's Code scope](https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/childrens-information/childrens-code-guidance-and-resources/age-appropriate-design-a-code-of-practice-for-online-services/services-covered-by-this-code/), [FTC COPPA scope](https://www.ftc.gov/business-guidance/resources/childrens-online-privacy-protection-rule-not-just-kids-sites)) **Recommendation / Counsel**
3. Publish a legal-identity imprint, privacy notice, Terms/EULA, Community Rules, age label, and support/privacy/reporting routes before account creation. Obtain processor contracts and transfer safeguards; implement data-subject rights, deletion, backup expiry, incident response, moderation, and retention controls. **Law**
4. Preserve the persistence promise precisely: progression becomes persistent at Closed Beta and has no planned wipes; acknowledged transactions are not silently rewritten. The promise does not override valid account deletion, legal holds, correction of defects through audited compensating commands, or an honestly disclosed service shutdown. **Recommendation / Counsel**
5. Ship signed Windows executables, a Developer-ID-signed/notarized/stapled Universal 2 macOS app, and a tested portable Linux x86_64 folder through separate Butler channels. Keep itch.io on **No payments**, not **$0 or Donate**. ([Microsoft signing options](https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/code-signing-options), [Apple notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution), [itch.io pricing](https://itch.io/docs/creators/pricing), [Butler pushing](https://itch.io/docs/butler/pushing.html)) **Platform / Recommendation**

## Assumptions

- The operator and operational establishment are in Frankfurt am Main, Germany. The operator's legal identity, legal form, serviceable address, tax status, headcount, and trader/business status are not yet known.
- The public MVP is a continuing online service with open first-party account registration. It has no advertising, sale, subscription, loot-box purchase, in-game purchase, paid entitlement, donor benefit, or player-to-player real-money market.
- itch.io hosts downloadable clients. The game operates its own account and authoritative server; an itch.io account or purchase is not required to play.
- itch.io is configured as **No payments**. Under itch.io's own documentation that makes all files freely downloadable and disables project payments. This is materially different from **$0 or Donate**, where a payer receives itch.io ownership and a non-payer only downloads files. ([itch.io pricing](https://itch.io/docs/creators/pricing)) **Platform**
- Goodwill support is taken only on a separate external page/provider. It gives no access, ownership, queue priority, cosmetic, title, credit, vote, influence, service commitment, or other benefit.
- Persistent gameplay data includes accounts, characters, progression, inventory, Gold, Skills, immutable economy/audit history, and compact Durable Operation Receipts. A receipt is operationally permanent only while its associated persistent account/character data exists.
- User communication is finite Party Chat and Map Chat. There is no direct messaging or voice chat in the MVP unless the scope is changed.
- Telemetry means crash diagnostics, performance/feature metrics, security events, and anti-abuse signals. There is no advertising or cross-service tracking.
- The supported client floor is Windows 11 x86_64, macOS 14+ with one Universal 2 app containing arm64 and x86_64 slices, and Linux x86_64 tested on a clean, fully updated Ubuntu 24.04 LTS baseline.

Changing any assumption reopens the affected conclusions.

## Launch-decision table

| Decision | Launch answer | Classification | Evidence and consequence |
|---|---|---|---|
| Unrestricted worldwide registration | **No. Use an allowlist.** | Recommendation / Counsel | GDPR applies through the Frankfurt establishment; local laws can apply in target countries. Brazil's LGPD reaches offers to people in Brazil, and its ECA Digital is already in force. UK GDPR reaches offers to UK users. ([GDPR Article 3](https://eur-lex.europa.eu/eli/reg/2016/679/art_3/oj), [Brazil LGPD Article 3](https://www.gov.br/anpd/pt-br/centrais-de-conteudo/outros-documentos-e-publicacoes-institucionais/lgpd-en-lei-no-13-709-capa.pdf), [ICO territorial scope](https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/personal-information-what-is-it/who-does-the-uk-gdpr-apply-to/)) |
| MVP age model | **Prefer 18+ with effective access restriction; otherwise build a child service deliberately.** | Recommendation / Counsel | A German minor's contract may require representative consent; GDPR Article 8 addresses child consent, not general capacity to contract. COPPA, the UK Children's Code, Brazil ECA Digital, and German youth-media rules use different scopes and ages. ([BGB sections 2 and 107](https://www.gesetze-im-internet.de/englisch_bgb/englisch_bgb.html), [GDPR Article 8](https://eur-lex.europa.eu/eli/reg/2016/679/art_8/oj), [Brazil ECA Digital](https://www.gov.br/anpd/pt-br/assuntos/eca-digital/eca-digital-english)) |
| Germany online-game age label | **Required before/at launch.** | Law | Since 1 June 2026, providers offering their own online game must show a clearly perceptible age classification before or at the start of the offering; the assessment also considers durable risks from communication, purchase, gambling-like, excessive-use, and data-sharing features. ([JMStV section 5c](https://www.gesetze-bayern.de/Content/Document/JMStV-5c), [JMStV section 5](https://www.gesetze-bayern.de/Content/Document/JMStV-5), [KJM implementation notice](https://www.kjm-online.de/themen/technischer-jugendmedienschutz/alterseinstufung/)) |
| Controller identity and public contact | **Resolve and publish.** | Law | GDPR privacy information must name and contact the controller and, where applicable, DPO. A business-like digital service should also carry a readily recognizable, directly accessible imprint with the section 5 DDG particulars; applicability to a free hobby service is fact-sensitive, so publishing the complete imprint is the conservative route. ([GDPR Article 13](https://eur-lex.europa.eu/eli/reg/2016/679/art_13/oj), [DDG section 5](https://www.gesetze-im-internet.de/ddg/__5.html)) |
| Privacy notice and lawful-basis map | **Required before collection.** | Law | The notice must cover purposes, legal bases, legitimate interests, recipients, third-country transfers, retention periods/criteria, rights, complaint route, required fields/consequences, and automated decisions. ([GDPR Articles 12–14](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng)) |
| Processor and transfer contracts | **Required before production data enters a vendor.** | Law | Article 28 terms are required for processors; Chapter V requires adequacy or safeguards for third-country transfers. The EU SCCs are a transfer tool, not a substitute for assessing the destination and supplemental measures. ([GDPR Articles 28 and 44–49](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng), [Commission SCCs](https://commission.europa.eu/law/law-topic/data-protection/international-dimension-data-protection/standard-contractual-clauses-scc_en), [EDPB transfer recommendations](https://www.edpb.europa.eu/documents/recommendation/recommendations-012020-on-measures-that-supplement-transfer-tools-to_en)) |
| Optional telemetry | **Off by default; separate opt-in.** | Law / Recommendation | Reading or writing information on a user's terminal requires informed consent unless strictly necessary to transmit a message or provide the service expressly requested. The rule is not limited to browser cookies. ([TDDDG section 25](https://www.gesetze-im-internet.de/ttdsg/__25.html), [EDPB consent guidance](https://www.edpb.europa.eu/documents/guideline/guidelines-052020-on-consent-under-regulation-2016679_en)) |
| Security, anti-cheat, and audit data | **Collect the minimum under a documented legitimate-interest assessment.** | Law / Recommendation | Legitimate interest requires a real lawful interest, necessity, and a balancing test. Do not deploy invasive device or kernel inspection without a new DPIA and counsel review. ([GDPR Articles 5, 6, 21, 25, 32 and 35](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng), [EDPB legitimate-interest guidance](https://www.edpb.europa.eu/news/edpb-adopts-opinion-on-processors-guidelines-on-legitimate-interest-statement-on-draft_en)) |
| Party/Map Chat under the DSA | **Classification unresolved; implement a conservative baseline anyway.** | Counsel / Recommendation | The DSA excludes dissemination-to-the-public functionality that is minor and purely ancillary from “online platform” status, and “public” generally means a potentially unlimited audience. Finite Party/Map Chat may therefore be ancillary or not public, but storage of user text can still raise hosting-service questions. Obtain German/EU counsel on the exact topology and retention. Regardless, provide reporting, reasoned moderation, an appeal/contact path, and transparent rules. ([DSA recitals 13–14 and Articles 14–16](https://eur-lex.europa.eu/eli/reg/2022/2065/oj/eng), [Bundesnetzagentur intermediary-service duties](https://www.bundesnetzagentur.de/DE/Fachthemen/DSC/1_Themen/PflichtenVermittlunggsdienste/start.html)) |
| Free service means “no consumer law” | **False on the working assumption.** | Law / Counsel | German digital-product rules also apply when a consumer provides personal data unless those data are processed only to supply the product or satisfy legal duties. Required security updates, conformity remedies, and rules for service changes cannot simply be disclaimed. Trader/consumer status and the withdrawal flow need counsel confirmation. ([BGB sections 312(1a), 327, 327f, 327r and 327s](https://www.gesetze-im-internet.de/englisch_bgb/englisch_bgb.html), [BGB section 307](https://www.gesetze-im-internet.de/bgb/__307.html)) |
| Persistence promise | **Contractually state “persistent from Closed Beta; no planned wipes,” with narrow, transparent exceptions.** | Recommendation / Counsel | Do not claim guaranteed perpetual service or ownership/cash value. State that valid erasure ends access and progression; defects and fraud are corrected through auditable compensating commands; catastrophic/legal/security action is disclosed; material service changes follow mandatory consumer rules. |
| External goodwill donations | **Keep operationally and contractually separate.** | Counsel / Recommendation | An unremunerated transfer can be a gift under BGB section 516, but tax, VAT, fundraising, refund, and consumer characterization depend on the operator/provider facts. Do not issue tax-deductible donation receipts unless the recipient qualifies under German tax law. ([BGB section 516](https://www.gesetze-im-internet.de/bgb/__516.html), [EStG section 10b](https://www.gesetze-im-internet.de/estg/__10b.html), [AO section 52](https://www.gesetze-im-internet.de/ao_1977/__52.html)) |
| Windows unsigned build | **Do not ship it.** | Recommendation | Standalone Win32 software outside the Store is not being treated here as legally required to use MSIX, but unknown unsigned code can be blocked by Smart App Control and creates avoidable warnings. Sign and timestamp every shipped PE/installer with a publicly trusted code-signing identity. MSIX, if chosen, must be validly signed and trusted. ([Smart App Control](https://learn.microsoft.com/en-us/windows/apps/develop/smart-app-control/overview), [MSIX signing](https://learn.microsoft.com/en-us/windows/msix/package/signing-package-overview)) |
| macOS unsigned/unnotarized build | **Blocked.** | Platform | Outside the Mac App Store, use Developer ID Application signing, hardened runtime, secure timestamp, notarization via `notarytool`, and stapling. A `.pkg` additionally needs Developer ID Installer. Every executable/library slice must be signed, and Universal 2 means arm64 and x86_64. ([Apple Developer ID](https://developer.apple.com/help/account/certificates/create-developer-id-certificates), [Apple notarization requirements](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution), [Apple universal binary](https://developer.apple.com/documentation/apple-silicon/building-a-universal-macos-binary)) |
| itch.io payment mode | **No payments only.** | Platform | Do not use `$0 or Donate`, paid files, rewards, goals, or purchase-gated ownership. Upload the actual builds and set accurate platforms/metadata. ([itch.io pricing](https://itch.io/docs/creators/pricing), [quality guidelines](https://itch.io/docs/creators/quality-guidelines)) |

## Privacy operating model

### Controller, contact, imprint, and governance

Before collection, identify the natural person or entity that decides why and how account/game data are processed. Publish:

- legal name, legal form where applicable, serviceable geographic address, email, and a rapid direct-contact route;
- authorized representative, register and registration number, VAT ID, and supervisory authority where applicable;
- privacy contact and the Hessian supervisory authority complaint route; the Hessian Commissioner supervises private organizations established in Hesse; and
- DPO contact only if a DPO is appointed. GDPR Article 37 and BDSG section 38 require a DPO in specified cases, including regular large-scale monitoring, DPIA-triggering processing, or ordinarily at least 20 people constantly engaged in automated processing. ([HBDI jurisdiction](https://datenschutz.hessen.de/ueber-uns/aufgaben-und-organisation), [BDSG section 38](https://www.gesetze-im-internet.de/bdsg_2018/__38.html), [GDPR Article 37](https://eur-lex.europa.eu/eli/reg/2016/679/art_37/oj)) **Law**

Keep the imprint reachable from the website, itch.io page, launcher, and in-game legal menu. Keep privacy, Terms/EULA, Community Rules, age classification, third-party notices, and support/report links available before account acceptance and afterward without requiring login. **Recommendation**

Maintain a Record of Processing Activities even if fewer than 250 people work for the operator: the Article 30 small-organization exception does not cover non-occasional processing, and persistent accounts are continuous rather than occasional. Record purposes, categories, recipients, transfers, deletion periods, and security controls. ([GDPR Article 30](https://eur-lex.europa.eu/eli/reg/2016/679/art_30/oj)) **Law**

### Proposed purpose and lawful-basis map

The final Record of Processing Activities and privacy notice should instantiate this map after the data schema and vendors are known:

| Purpose | Minimum data | Proposed GDPR basis | Conditions |
|---|---|---|---|
| Register, authenticate, secure recovery, provide characters and persistent progression | account ID, email or login identifier, password verifier/passkey metadata, age-band result, character/progression state | Article 6(1)(b), contract | Do not demand real name, full birth date, address, phone, or itch.io identity unless a separately documented necessity exists. |
| Execute and recover authoritative gameplay transactions | account/character pseudonymous IDs, command/order/version fields, economy/audit events, Durable Operation Receipts | Article 6(1)(b), contract | Receipts and audit events live as long as associated persistent data; they are not a separate indefinite archive. |
| Prevent compromise, cheating, duplication, spam, and abuse | account ID, IP/security event, session/device/app version, narrowly selected anti-abuse signal | Article 6(1)(f), legitimate interests | Complete and retain an interest/necessity/balancing assessment; offer Article 21 objection handling; avoid invasive device inspection. |
| Deliver Party Chat and Map Chat | account/character ID, channel/map/party, timestamp, message, report linkage | Article 6(1)(b) for delivery; Article 6(1)(f) for safety/moderation | Short rolling buffer; no advertising profiling; no inferred special-category profile; no direct or voice chat in MVP. |
| User-initiated support and crash report | contact, report text, attachment, diagnostic snapshot chosen by user | Article 6(1)(b) where needed to provide support; otherwise explicit Article 6(1)(a) consent | Preview/redact where practical; never silently attach unrelated files or process lists. |
| Optional product/performance telemetry | pseudonymous session, client/build/OS class, event/performance/error data | Article 6(1)(a) consent, plus TDDDG section 25 consent where terminal access is not strictly necessary | Separate, granular, off by default, equally easy withdrawal; core play remains available after refusal. |
| Mandatory legal, incident, rights, and accounting records | only the evidence required for the duty/claim | Article 6(1)(c), legal obligation; Article 6(1)(f) for narrowly scoped legal claims where applicable | Segregate from product analytics and enforce legal-hold review/expiry. |
| External goodwill contribution | donor contact and provider/payment/tax record, no game ID | Article 6(1)(b) for the contribution/payment flow and 6(1)(c) for tax/accounting duties, subject to counsel | Separate notice and processor/controller analysis; never join to account/progression. |

Every processing operation requires one actual basis; Terms acceptance is not blanket privacy consent. Consent must be freely given, specific, informed, unambiguous, provable, and withdrawable without detriment. ([GDPR Articles 6 and 7](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng), [EDPB consent guidance](https://www.edpb.europa.eu/documents/guideline/guidelines-052020-on-consent-under-regulation-2016679_en)) **Law**

### Processors, sub-processors, and transfers

Create a vendor register covering hosting, database, backup, CDN/download, transactional email, support, crash reporting, analytics, moderation, age assurance, and contribution/payment providers. For each vendor record role, purpose, data fields, locations, support access locations, subprocessors, retention, security, deletion/return, incident notice, and transfer mechanism. **Recommendation**

For a processor, execute Article 28 terms before use. Require documented instructions, confidentiality, Article 32 security, subprocessor authorization/change notice, rights and incident assistance, deletion/return at end, and audit information. itch.io and a payment provider may be independent controllers for their own platform/payment purposes rather than the game's processors; determine and disclose the actual role instead of labeling every vendor a processor. ([GDPR Article 28](https://eur-lex.europa.eu/eli/reg/2016/679/art_28/oj), [itch.io Terms](https://itch.io/docs/legal/terms)) **Law / Counsel**

Prefer EU/EEA storage and support. For each access or transfer outside the EEA, document the Article 44 mechanism: applicable adequacy decision; for a US recipient, verify its current EU-U.S. Data Privacy Framework listing and covered data; otherwise use the correct 2021 SCC module, perform a transfer-impact assessment, and add effective technical/organizational measures. Recheck vendor and legal changes. ([BfDI international transfers](https://www.bfdi.bund.de/DE/Fachthemen/Datenschutzpraxis/Internationaler-Datentransfer/Internationaler-Datentransfer-node.html), [Commission Implementing Decision 2021/914](https://eur-lex.europa.eu/legal-content/EN/TXT/?uri=CELEX%3A32021D0914)) **Law**

### Telemetry, chat, security logs, and Durable Operation Receipts

- **Core operational metrics:** Collect only server-side counters or genuinely anonymous aggregates where possible. If re-identification is reasonably possible, treat them as personal data. **Law / Recommendation**
- **Optional client telemetry:** use a separate opt-in control; record notice version, choice, and time; do not gate play. A local auth token or settings file strictly necessary for the expressly requested game can use the TDDDG section 25(2) exception, but unrelated analytics cannot inherit that exception. ([TDDDG section 25](https://www.gesetze-im-internet.de/ttdsg/__25.html)) **Law**
- **Crash reports:** show what will be sent or give a concise category preview; remove chat, access tokens, home-directory paths, usernames, and raw memory unless essential and separately justified. **Recommendation**
- **Party/Map Chat:** publish prohibited-content and conduct rules; provide the accepted per-character mute and message-report controls; acknowledge report submission; preserve only the reported excerpt and nearby context needed for review; show the speaker what channel/audience receives a message. Treat DSA status as unresolved, not as an assumed online-platform classification. A broader player-block relationship or post-submission report-status workflow is outside the accepted MVP and should be added only if counsel identifies a concrete legal need and the product scope is deliberately changed. **Counsel / Recommendation**
- **Security/audit logs:** separate from product analytics, pseudonymize identifiers where workable, encrypt, restrict by role, log privileged access, and make integrity-sensitive records append-only/tamper-evident. Do not copy raw chat into general logs. **Recommendation**
- **Durable Operation Receipts:** classify as account-linked operational personal data whenever they can be tied to a player. “Permanent” means for the lifetime of the associated persistent account/character data, so retries remain idempotent and acknowledged transactions cannot duplicate. A valid erasure removes or irreversibly anonymizes receipts and economy/audit links unless a documented legal/security hold applies. Backup expiry and deletion markers must prevent restored data from resurrecting an erased account. This preserves the persistence contract without claiming an Article 17 exception that does not exist. ([GDPR Articles 5 and 17](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng)) **Law / Recommendation**

### Rights and deletion behavior

Provide an authenticated privacy portal or documented email process that supports access, correction, erasure, restriction, objection, portability, consent withdrawal, and complaint. Respond without undue delay and normally within one month; extensions require the Article 12 notice. ([GDPR Articles 12 and 15–22](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng)) **Law**

Concrete behavior:

1. **Access/export:** produce human-readable disclosure plus structured JSON for account/profile, authored chat still held, character/progression/inventory, account-linked economy history and Durable Operation Receipts, and relevant moderation decisions, subject to the rights of others and lawful security redactions. Article 20 portability applies to automated data provided by the player and processed on consent/contract; do not falsely label every inferred/server datum portable. **Law / Recommendation**
2. **Correction:** allow profile correction. Correct transaction/progression defects through an audited compensating command; do not rewrite acknowledged history silently. **Recommendation**
3. **Deletion:** verify the requester, disable the account promptly, delete or irreversibly anonymize live personal data within 30 days unless a narrower documented exception/hold applies, and confirm completion. Deletion permanently ends access to characters and progression; warn immediately before confirmation. **Recommendation**
4. **Restriction/hold:** tag and segregate restricted or legally held records so product, moderation, analytics, and support workflows do not continue ordinary use. Record hold owner, scope, basis, review date, and release. **Recommendation**
5. **Backups:** do not promise selective editing of immutable backups. Keep backups isolated from ordinary use, expire them on a fixed short cycle, keep an erasure marker outside the restored dataset, and reapply deletion before a restored service becomes authoritative. The GDPR requires storage limitation and erasure, including proactive deletion when purpose expires. ([BfDI deletion-concept explanation](https://www.bfdi.bund.de/SharedDocs/Downloads/DE/DokumenteBfDI/AccessForAll/2023/2021_Loeschkonzept-BfDI.pdf?__blob=publicationFile&v=2)) **Law / Recommendation**
6. **Inactivity and service end:** do not silently purge inactive progression while promising persistence. Define a dormant-account review and contact policy in the Terms/privacy notice. At service end, give reasonable advance notice, stop new contributions, provide export where useful, state the final deletion date, and apply mandatory digital-service termination rules. **Recommendation / Counsel**

## Proposed data-retention schedule

The periods below are launch policy proposals, not statutory safe harbors. Validate them against the final schema, capacity model, abuse rate, insurance, and counsel. GDPR requires purpose-linked periods or criteria and periodic review; “indefinite” is not a default. ([GDPR Articles 5(1)(e) and 13(2)(a)](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng))

| Record | Live retention | Deletion/anonymization behavior | Basis and note |
|---|---|---|---|
| Account/login/contact and age-band result | Account life | Delete within 30 days after verified erasure/contract end, except narrow hold; retain only non-reversible suppression token if needed to honor a safety/legal block | Contract; minimize age data to a band/result, not identity document or full date, unless an approved age-assurance design requires more. |
| Character, inventory, Skills, Gold, Reset/progression state | Account life, including persistence from Closed Beta | Delete or irreversibly anonymize with account erasure; do not restore from backup | Contract and the disclosed persistence promise. |
| Economy/audit history and Durable Operation Receipts | Lifetime of associated persistent account/character data | Delete or irreversibly anonymize the player link with associated erasure; retain only a documented case subset under an active security/legal hold | Contract/security. Operational permanence is coextensive with associated persistent data. |
| Active session/authentication material | Session; refresh credentials no longer than 30 days without rotation | Revoke immediately on logout, compromise, password reset, or deletion; remove expired material automatically | Contract/security. Store password verifiers, never recoverable passwords. |
| Routine IP/login/security events | 90 rolling days | Automatic purge; extend only an identified incident/case subset to 180 days after case closure | Legitimate interest, supported by a written balancing assessment. |
| Optional raw telemetry/performance events | 30 days | Delete raw events; keep only genuinely anonymous aggregates | Consent. Withdrawal stops future collection and deletes linkable raw data unless already irreversibly anonymized. |
| User-submitted crash report/support attachment | 90 days after ticket closure | Delete attachments first; retain a redacted resolution summary up to 24 months | Contract/consent or legitimate interest by case. |
| Unreported Party/Map Chat buffer | 7 days | Rolling deletion | Contract/safety; enough for prompt reports without building a conversation archive. |
| Reported chat excerpt and moderation case | 180 days after case closure | Delete raw surrounding chat; retain decision metadata up to 24 months | Safety/claims. Notify players of the distinction. |
| Suspension/ban evidence | Temporary ban term plus 12 months; permanent-ban minimum evidence while ban remains, reviewed annually | Minimize to decision, reason, essential evidence, appeal, and pseudonymous enforcement identifier | Legitimate interest/legal claims; do not retain unrelated chat or device data. |
| Privacy request, consent, objection, and response proof | Three years from closure/withdrawal, then end-of-year purge | Redact request payload after fulfillment; retain minimum compliance evidence | Risk-based claims/compliance period aligned to the ordinary three-year German limitation period; counsel must confirm the exact start/end. ([BGB sections 195 and 199](https://www.gesetze-im-internet.de/englisch_bgb/englisch_bgb.html)) |
| Incident/breach case file | Three years after closure, longer only for an active claim/order | Minimize affected-data copies; retain decisions, notices, and remediation proof | GDPR requires breach documentation but sets no universal duration; three years is proposed, not statutory. ([GDPR Article 33(5)](https://eur-lex.europa.eu/eli/reg/2016/679/art_33/oj)) |
| Production backups | 35-day rolling encrypted cycle | No ordinary access; expiry destroys old copies; erasure marker is applied on every restore before service; test quarterly | Storage limitation and operational recovery. |
| Donation/payment/accounting record | Keep only the provider/tax record legally required; proposed eight years for booking vouchers where HGB/UStG applies, longer only where another rule does | Never join to game account; purge ancillary support/provider exports sooner | German commercial records and invoice duties include eight-year periods in stated cases. Applicability depends on operator/tax facts. ([HGB section 257](https://www.gesetze-im-internet.de/hgb/__257.html), [UStG section 14b](https://www.gesetze-im-internet.de/ustg_1980/__14b.html)) |
| Release/legal acceptance record | Account life plus three years after contract end | Retain terms/privacy version hashes, acceptance time, and essential account key; purge content not needed as proof | Contract/legal claims; counsel-confirmed schedule. |

Run monthly automated expiry, quarterly sample verification, and an annual purpose/period review. Metrics should show oldest record by class, deletion failures, held-record count, backup generation age, and restored-erasure tests. **Recommendation**

## Security, breach, DPIA, and accountability

- Implement Article 25 privacy by design/default and Article 32 measures proportionate to risk: least privilege, MFA for privileged users, encryption in transit/at rest, separated production access, secrets/key rotation, secure password hashing, patching, vulnerability intake, tested restoration, audit integrity, and an incident runbook. ([GDPR Articles 25 and 32](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng)) **Law / Recommendation**
- Require processors to notify the controller without undue delay. The controller must notify the competent authority without undue delay and, where feasible, within 72 hours after awareness unless the breach is unlikely to risk rights/freedoms; communicate to affected people without undue delay when high risk; document every breach and the decision whether to notify. ([GDPR Articles 33–34](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng), [EDPB breach guidance](https://www.edpb.europa.eu/our-work-tools/our-documents/guidelines/guidelines-92022-personal-data-breach-notification-under_en)) **Law**
- Perform and record a DPIA screening before Closed Beta persistence begins and again before optional telemetry, age assurance, behavioral anti-cheat, or expanded chat. A DPIA is mandatory when the final processing is likely to create high risk, including listed large-scale/systematic cases. If residual high risk remains, consult the authority before processing. ([GDPR Articles 35–36](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng)) **Law / Recommendation**
- Do not collect special-category data intentionally. Free text can nevertheless reveal health, religion, sexuality, politics, or ethnicity. Do not infer, tag, or profile those attributes; tightly limit moderation access and redact exports involving other players. **Recommendation**

## Age, accounts, chat, and community safety

### Germany and the EEA

GDPR Article 8's 16-year threshold concerns consent offered directly to a child for an information-society service; it does not make every 16-year-old able to enter all Terms contracts. Germany's civil rules make 7–17-year-olds limited in contractual capacity where the declaration is not merely legally beneficial. Because these Terms impose conduct, license, suspension, and data obligations, counsel should not assume the account is “merely beneficial.” ([GDPR Article 8](https://eur-lex.europa.eu/eli/reg/2016/679/art_8/oj), [BGB sections 106–108](https://www.gesetze-im-internet.de/englisch_bgb/englisch_bgb.html)) **Law / Counsel**

Independently of account age, the game must display the current German online age classification. The assessment must consider durable communication/contact and excessive-use risks, not only fantasy-combat imagery. If an under-18 product is chosen, use age-appropriate notices, high-privacy defaults, the accepted per-character mute and message-report controls, parental controls where applicable, no manipulative engagement nudges, and a documented child-safety escalation process. Whether a broader player-block relationship is legally required for the chosen audience and territories is a counsel-dependent scope question, not an MVP commitment. ([JMStV sections 5 and 5c](https://www.gesetze-bayern.de/Content/Document/JMStV-5), [KJM games overview](https://www.kjm-online.de/themen/aufsicht-internet/games/)) **Law / Recommendation / Counsel**

### United States COPPA

A general-audience service is covered when it has actual knowledge it collects personal information from an under-13 child; asking for and receiving a birth date can create that knowledge. A child-directed service cannot escape the rule through an age clause. If the MVP does not implement COPPA parental notice/verified consent/access/deletion controls, use a neutral age screen, block under-13 registration, and promptly delete/disable if later obtaining actual knowledge. ([FTC COPPA guidance](https://www.ftc.gov/business-guidance/resources/childrens-online-privacy-protection-rule-not-just-kids-sites), [COPPA Rule](https://www.ftc.gov/legal-library/browse/rules/childrens-online-privacy-protection-rule-coppa)) **Law / Recommendation**

### United Kingdom

The UK GDPR applies to an overseas organization offering services to UK individuals. The statutory Children's Code covers online games likely to be accessed by under-18s, not only services aimed at them, and expects high-privacy defaults, minimization, a DPIA, and age-appropriate application. ICO guidance is being updated for 2025–2026 legislative changes, so confirm territorial scope, UK representative, child-access assessment, and transfer duties with UK counsel before adding the UK to the allowlist. ([ICO UK GDPR scope](https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/personal-information-what-is-it/who-does-the-uk-gdpr-apply-to/), [ICO Children's Code](https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/childrens-information/childrens-code-guidance-and-resources/age-appropriate-design-a-code-of-practice-for-online-services/)) **Law / Counsel**

### Brazil

Brazil's LGPD applies when processing is aimed at offering services to individuals in Brazil or data are collected there. The ECA Digital has been in force since 17 March 2026 for technology products/services directed to or likely accessed by children/adolescents. ANPD states that it imposes risk prevention, parental supervision, reliable age assurance, electronic-game, and advertising duties. The statute specifically applies communication safeguards to games likely accessed by minors. As of this note, ANPD is still publishing/finalizing implementation parameters and scheduled an adaptation/monitoring period for August–November 2026. Geoblock Brazil until Brazilian counsel confirms classification and the final age-assurance/game-safety implementation. ([Brazil LGPD Article 3](https://www.gov.br/anpd/pt-br/centrais-de-conteudo/outros-documentos-e-publicacoes-institucionais/lgpd-en-lei-no-13-709-capa.pdf), [ANPD ECA Digital timeline](https://www.gov.br/anpd/pt-br/assuntos/eca-digital/eca-digital-english), [Law 15.211/2025](https://www.planalto.gov.br/ccivil_03/_ato2023-2026/2025/lei/l15211.htm)) **Law / Counsel**

### Conservative community baseline

Even if DSA online-platform status is rejected after counsel review:

- Terms describe content restrictions and moderation measures in plain language;
- Community Rules prohibit harassment, hate, grooming/sexual exploitation, doxxing, threats, spam, impersonation, cheating, unlawful content, and attempts to evade enforcement;
- clients offer per-character mute and message report, return a submission receipt, and provide an escalation route for imminent threats and child-safety matters; a broader player-block relationship or ongoing report-status UX requires a later, counsel-supported scope decision;
- moderation actions state rule, evidence category, duration, appeal route, and whether automation was used;
- enforcement is proportionate and consistent, with an appeal by a different reviewer where practicable; and
- transparency statistics use anonymous aggregates.

This is a risk-based baseline and preserves optionality if the game is later treated as a hosting/intermediary service. DSA Article 14 independently emphasizes transparent terms and proportionate enforcement for intermediary services; Article 16 sets notice-and-action duties for hosting services. ([DSA Articles 14 and 16](https://eur-lex.europa.eu/eli/reg/2022/2065/oj/eng)) **Recommendation / Counsel**

If counsel concludes that DSA Article 16 applies, the operator must add its required confirmation of receipt and communicate the decision on the report without undue delay. That can be delivered as messages; this note does not promise an ongoing report-status interface. **Law / Counsel**

## Terms/EULA and persistence contract

Use one acceptance flow with unchecked affirmative acceptance, links before acceptance, a downloadable/durable copy, version and timestamp evidence, and a separate privacy notice. Terms acceptance must not be used as consent for optional telemetry. **Recommendation**

The Terms/EULA should state:

1. **Operator and contract:** legal entity/person, contact, supported territories, age eligibility, contract formation, supported systems, service dependencies, and mandatory consumer rights.
2. **Client license:** personal, revocable, non-exclusive client-use license; prohibited tampering/cheating narrowly defined; third-party licenses prevail for their components.
3. **Account:** one person's credentials, security duties, recovery, no transfer/sale, and no real-money value or property representation for accounts, characters, items, Gold, Skills, or Resets. Whether local law recognizes any additional player interest is a counsel question, not something a label can conclusively decide.
4. **Persistent progression:** “The final planned wipe occurs before Closed Beta. Progression from the start of Closed Beta is intended to persist into the public MVP, and no routine wipe is planned.” Define valid erasure, audited compensating corrections, fraud/security remedies, and service discontinuation separately. Do not reserve an unlimited right to erase or modify anything for any reason.
5. **Updates and changes:** supported-period security updates; valid reasons and clear notice for changes; durable advance notice and statutory termination rights where a change impairs access/use. BGB sections 327f and 327r impose these rules where the personal-data-supported digital-service regime applies. ([BGB sections 327f and 327r](https://www.gesetze-im-internet.de/englisch_bgb/englisch_bgb.html)) **Law / Counsel**
6. **Conduct and moderation:** Community Rules incorporation, reports, evidence, sanctions, appeal, emergency action, and content license limited to delivering/moderating the communication—not a sweeping commercial license to private chat.
7. **Suspension/termination:** objective material/repeated-breach grounds, proportionate temporary measures where possible, reason notice unless law/safety prevents it, appeal, player termination at any time, and the consequences for progression and deletion.
8. **Availability and shutdown:** no guarantee of uninterrupted/perpetual operation; reasonable planned-maintenance and shutdown notice; export/deletion timeline; mandatory rights preserved.
9. **Liability:** no exclusion that violates German mandatory law; standard terms must be clear and cannot unreasonably disadvantage consumers. Have German counsel draft liability, warranty, indemnity, governing-law, and forum clauses. ([BGB sections 307–309](https://www.gesetze-im-internet.de/englisch_bgb/englisch_bgb.html)) **Law / Counsel**
10. **Consumer information/withdrawal:** determine the exact BGB/EGBGB pre-contract information, contract confirmation, withdrawal, conformity, remedy, and termination flow for a continuing personal-data-supported service. Being free does not by itself remove the regime. ([BGB sections 312(1a), 312d, 312g and 327](https://www.gesetze-im-internet.de/englisch_bgb/englisch_bgb.html), [EGBGB Article 246a](https://www.gesetze-im-internet.de/bgbeg/art_246a__1.html)) **Law / Counsel**

## Donation separation

Implement the goodwill contribution as a separate legal/data flow:

- itch.io project setting remains **No payments**; never use `$0 or Donate`, paid files, ownership keys, rewards, or goals;
- contribution page says the game is free, contribution is optional, no purchase is required, and the contributor receives no game or community benefit, priority, recognition, influence, access, commitment, or ownership;
- do not ask for game account, character name, or itch.io identity; do not import payer data into the game database;
- publish a short contribution privacy notice naming the provider's role and transfers;
- do not call it tax-deductible or issue a donation receipt without confirmed eligibility under EStG/AO; and
- have German tax/consumer counsel decide gift, income, VAT, refund/withdrawal, bookkeeping, and fundraising wording after the operator entity and payment provider are chosen.

Any donor role, badge, name listing, cosmetic, vote, faster queue, private channel, content access, or promised roadmap influence breaks the no-benefit assumption and reopens monetization, consumer, tax, privacy, and itch.io decisions. **Recommendation / Counsel**

## Platform release matrix

| Target | Release artifact | Signing/gate | Validation before push | itch.io channel |
|---|---|---|---|---|
| Windows 11 x86_64 | Portable game directory with one top-level signed launcher/game executable; use `.itch.toml` only when launch/prerequisite control is needed | Authenticode-sign and timestamp all shipped `.exe`/`.dll` with a publicly trusted production identity. If MSIX is later chosen, Windows requires a valid signature and a certificate trusted on the device. | Clean Windows 11 x64 install; standard-user install/run/update/uninstall; signature verification; SmartScreen/Smart App Control behavior; no unexpected admin request; malware scan; network and crash-consent checks | `windows-x86_64` |
| macOS 14+ Universal 2 | Stapled `.app` bundle in a Butler-pushed folder; a ZIP may contain the already-stapled app for a separate direct-download workflow, but a ZIP itself cannot be stapled | Developer ID Application, hardened runtime, secure timestamp, correct entitlements, nested-code signing, `notarytool` Accepted result, staple. Use Developer ID Installer only if shipping `.pkg`. | `lipo`/architecture verification for every native executable/library; `codesign --verify --deep --strict`; `spctl` assessment; `stapler validate`; fresh Intel and Apple-silicon macOS 14+ tests; offline first launch of stapled artifact | `macos-universal2` |
| Linux x86_64, Ubuntu 24.04 baseline | Portable folder with x86_64 binary, relative launcher, bundled non-system libraries, assets, license files, and optional `.itch.toml` | No macOS-style OS notarization gate is asserted for this direct portable build. Publish release hashes and, if maintained operationally, a detached project signature. Do not imply Ubuntu repository trust. | Clean updated Ubuntu 24.04 LTS amd64; executable bits; `ldd` unresolved check; GLIBC baseline; Wayland/X11/audio/input; standard-user paths; install/run/update/uninstall; no writes outside user locations | `linux-x86_64` |

Microsoft documents that unknown unsigned code can be blocked and that MSIX packages require signing. Apple requires Developer ID, hardened runtime, secure timestamp, and valid signatures for notarization, and its current command-line workflow uses `notarytool`; stapling makes the ticket available offline. A Universal 2 binary contains arm64 and x86_64 slices. itch.io recommends pushing install folders with Butler, uses channel names to tag builds, preserves Linux/macOS permissions, and provides manifest validation. ([Microsoft Smart App Control](https://learn.microsoft.com/en-us/windows/apps/develop/smart-app-control/overview), [Microsoft MSIX signing](https://learn.microsoft.com/en-us/windows/msix/package/signing-package-overview), [Apple notarization preparation](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution), [Apple custom notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow), [Apple Universal 2](https://developer.apple.com/documentation/apple-silicon/building-a-universal-macos-binary), [itch.io quick start](https://itch.io/docs/itch/integrating/quickstart.html), [itch.io validation](https://itch.io/docs/itch/integrating/manifest/validating-your-manifest.html)) **Platform / Recommendation**

For Linux, the supported promise is the tested Ubuntu 24.04 LTS x86_64 baseline—not every Linux distribution. Ubuntu 24.04 LTS remains security maintained through May 2029, but the game must publish its own exact runtime/hardware requirements and support policy. itch.io's Linux guidance recommends a portable folder with bundled required libraries and checking GLIBC compatibility. ([Ubuntu 24.04 LTS release notes](https://discourse.ubuntu.com/t/ubuntu-24-04-lts-noble-numbat-release-notes/39890), [itch.io Linux builds](https://itch.io/docs/itch/integrating/platforms/linux.html)) **Platform / Recommendation**

### itch.io publication obligations

- Create one downloadable project, upload actual builds directly, use Butler, and validate every platform/architecture/channel. Butler currently rejects builds above its documented 30 GB uncompressed limit. ([Butler pushing](https://itch.io/docs/butler/pushing.html)) **Platform**
- Mark only platforms actually tested; publish Windows 11 x86_64, macOS 14+ Universal 2, and Ubuntu 24.04 LTS x86_64 baseline plus CPU/RAM/GPU/storage/network requirements. Misclassification can cause delisting. ([itch.io quality guidelines](https://itch.io/docs/creators/quality-guidelines)) **Platform**
- Keep **No payments** and verify it from a logged-out session. Do not create individually priced files/rewards or payment ownership. ([itch.io pricing](https://itch.io/docs/creators/pricing)) **Platform**
- Page links: Terms/EULA, privacy, imprint, Community Rules, support, security reporting, age classification, third-party notices, and clearly separated external goodwill contribution explanation. **Recommendation**
- Accurately represent release status, multiplayer/network requirement, supported languages, content, and any generative-AI use. Do not ship malware, spyware, adware, misleading metadata, or content without rights. ([itch.io quality guidelines](https://itch.io/docs/creators/quality-guidelines), [itch.io Terms](https://itch.io/docs/legal/terms)) **Platform**
- itch.io's own Community Rules govern itch project comments/forums. The game's Community Rules separately govern in-game Party/Map Chat; make the boundary clear. ([itch.io Community Rules](https://itch.io/docs/general/community-rules)) **Platform / Recommendation**

## Third-party code, asset, and notice gate

Before each candidate build, generate a build-specific inventory of engines, native libraries, fonts, music, sound, artwork, data, and tools whose output carries conditions. For each item store origin, version/commit, copyright owner, exact license, modification status, redistribution permission, notice/attribution text, source-code/source-offer requirement, patent/trademark limits, and proof of purchase/permission. **Recommendation**

Ship `THIRD_PARTY_NOTICES.txt` and required license texts in every artifact and expose them in the legal menu/site. Fulfill the actual license, not merely an SPDX label: for example, GPLv3 object-code distribution carries corresponding-source conditions, while CC BY 4.0 requires specified attribution/license/change information. Do not use an asset until its commercial redistribution and online-game use are documented. ([GPLv3 section 6](https://www.gnu.org/licenses/gpl-3.0.html), [CC BY 4.0 legal code](https://creativecommons.org/licenses/by/4.0/legalcode.en), [SPDX specification](https://spdx.dev/use/specifications/)) **Law / Recommendation**

Record hashes of source input, notices, signed output, notarization result, and itch.io build ID in the release manifest so the exact distributed notices can be reconstructed. **Recommendation**

## Launch checklist

### Legal identity and documents

- [ ] Operator legal identity, legal form, serviceable address, register/VAT details, trader status, and responsible contacts confirmed.
- [ ] DDG imprint published in website, itch.io, launcher, and in-game legal menu.
- [ ] Privacy notice matches the production schema/vendors, with lawful bases, interests, recipients, transfers, periods, rights, HBDI complaint route, required data, and age logic.
- [ ] Terms/EULA and Community Rules reviewed by German consumer/game counsel; acceptance is versioned and available on a durable medium.
- [ ] German online age classification obtained/confirmed and displayed before or at the start of the offering under current JMStV.
- [ ] Territory allowlist, geoblocks, sanctions/export screen, and legal-change owner approved; “worldwide” removed from marketing until cleared.
- [ ] If UK or Brazil is enabled, territory-specific child/privacy assessment and required representative/age-assurance/safety implementation signed off by local counsel.

### Data protection and safety

- [ ] Record of Processing Activities, data-flow diagram, data inventory, legitimate-interest assessments, and DPIA screening completed.
- [ ] Processor DPAs, subprocessor list/change process, incident clauses, deletion/return terms, transfer inventory, adequacy/DPF verification or SCC/TIA controls completed.
- [ ] Optional telemetry off by default; consent record/withdrawal and no-detriment behavior tested. Core local storage documented as strictly necessary.
- [ ] Rights portal/email process tested end-to-end against live, search, analytics, moderation, vendor, and backup systems.
- [ ] Account erasure deletes/anonymizes progression, economy/audit links, and Durable Operation Receipts; active holds are narrow, owned, dated, and reviewed.
- [ ] 35-day backup expiry, erasure markers, and quarterly restore-without-resurrection test operational.
- [ ] Seven-day normal chat buffer, reported-context retention, per-character mute, message report with submission receipt, appeal/contact route, child-safety escalation, and privileged-access logs operational; no broader player-block relationship or ongoing report-status UX is implied.
- [ ] Security incident runbook includes processor escalation, awareness clock, 72-hour assessment/notification, user communication, evidence, and postmortem.

### Persistence and consumer contract

- [ ] Closed Beta start and last planned wipe are explicit; public wording says persistent/no planned wipes without guaranteeing perpetual service.
- [ ] Transaction correction uses audited compensating commands; no silent rollback of acknowledged critical transactions.
- [ ] Terms describe account deletion, security/fraud action, material changes, shutdown notice/export/deletion, remedies, and appeal.
- [ ] Required updates and supported periods are defined; material change and consumer withdrawal/termination flows are counsel-approved.

### Contributions

- [ ] itch.io is verified as **No payments**, not `$0 or Donate`.
- [ ] External contribution page has no game benefit and collects no game/character/itch identity.
- [ ] Provider privacy/transfer roles, tax/accounting retention, gift/VAT/refund wording, and receipt policy reviewed by German tax/consumer counsel.
- [ ] No tax-deductible donation claim or donation receipt unless eligibility is formally established.

### Release engineering

- [ ] Windows artifact is x86_64, Authenticode signed/timestamped, clean-system tested, and Smart App Control/SmartScreen behavior recorded.
- [ ] macOS artifact and all nested native code are Universal 2, Developer-ID signed with hardened runtime/secure timestamp, accepted by `notarytool`, stapled, and tested on clean Intel/Apple-silicon macOS 14+.
- [ ] Linux artifact is x86_64, portable, permission-correct, dependency/GLIBC checked, and tested on clean updated Ubuntu 24.04 LTS.
- [ ] `butler validate` passes per target; separate channels are pushed; install/update/uninstall and logged-out downloads are tested.
- [ ] itch.io metadata, supported platforms, minimum specs, age label, AI disclosure if applicable, and content rights are accurate.
- [ ] Build-specific third-party inventory, notices/licenses, source offers where required, artifact hashes, signature verification, notarization log, and itch build IDs are archived.

## Open legal facts

These facts materially change the answer and must be closed before the ticket becomes an implementation specification:

1. **Operator:** natural person, registered association, UG/GmbH, or other entity; trader/business status; actual Frankfurt address; register/VAT IDs; employees/contractors touching data; tax status; insurance.
2. **Territories:** the initial allowlist, marketing languages/regions, geolocation method, sanctions/export posture, and who owns ongoing jurisdiction review.
3. **Age audience:** 18+ restricted service or admitted minors; actual art/audience/marketing; age-assurance vendor and retained signal; parent/guardian verification; Brazil/UK availability.
4. **German age rating:** final fantasy violence, chat/contact risks, engagement mechanics, and the accepted JMStV/USK/self-regulatory classification route and descriptors.
5. **Consumer status:** exact account-formation flow, whether the operator is a trader and users consumers, withdrawal method, durable-medium delivery, promised support period, and discontinuation notice.
6. **DSA:** whether finite Party/Map Chat stores information “at the request” of players, whether any audience is potentially unlimited, whether the feature is minor/purely ancillary, and resulting hosting/intermediary duties. Do not assume online-platform status either way.
7. **Persistence wording:** exact shutdown, corruption, compromise, fraud, and legal-order clauses compatible with no planned wipes and auditable compensating corrections.
8. **Data/schema/vendors:** authentication fields, IP/device/anti-cheat signals, chat topology, analytics/crash payloads, support tools, infrastructure locations, subprocessors, and government-access/transfer risks.
9. **DPO/DPIA:** expected user scale and monitoring, under-18 access, anti-cheat intrusiveness, special-category exposure, and staff count under GDPR Article 37/BDSG section 38.
10. **Contributions:** recipient entity, provider, countries/currencies, terminology, refund/withdrawal, income/VAT treatment, bookkeeping, and whether any public recognition is contemplated.
11. **Content/IP:** final dependency and asset inventory, contractor assignments, trademarks, music/performance rights, generative-AI provenance/disclosure, and copyleft/source obligations.
12. **Platform identity:** Windows signing provider eligibility/identity, Apple Developer Program account/team/legal entity, key custody/HSM/CI access, bundle IDs, updater design, exact Linux packaging, and reproducible release ownership.

## Source-change watchlist

Recheck immediately before Closed Beta persistence and public launch:

- ANPD's final ECA Digital age-assurance parameters and post-November 2026 enforcement rules;
- ICO guidance after Data (Use and Access) Act updates;
- EU/US adequacy and each vendor's DPF status, subprocessors, and locations;
- KJM/JMStV implementation guidance for online-game labeling and age checks;
- itch.io pricing, quality, Terms, Butler size/channel, and app-manifest rules;
- Microsoft code-signing/Smart App Control guidance; and
- Apple Developer ID, notarization, entitlement, and supported-tool requirements.

The launch owner should record the date, reviewer, source version, and resulting change for every recheck. **Recommendation**
