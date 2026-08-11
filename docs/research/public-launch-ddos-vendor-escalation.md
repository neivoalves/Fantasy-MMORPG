# Public-launch DDoS and vendor escalation envelope

Research date: 11 August 2026  
Decision ticket: [Research the public-launch DDoS and vendor escalation envelope](https://github.com/neivoalves/Fantasy-MMORPG/issues/33)  
Upstream decision: [Choose deployment, observability, and disaster recovery](https://github.com/neivoalves/Fantasy-MMORPG/issues/26)

## Question and fixed context

What DDoS protection, limits, telemetry, support and escalation can the accepted staged topology actually rely on for:

- the cached Public Site and canonical itch.io download links;
- the Account Portal, public API and Nakama HTTP/WebSocket traffic;
- the public ENet/UDP Map endpoints; and
- a solo Launch Owner operating within an expected EUR 600–900 monthly range, a EUR 1,200 monthly hard ceiling and a EUR 15,000 rolling annual ceiling before VAT?

The answer must preserve the accepted security posture: layered temporary traffic controls are allowed, but a threshold alone never creates an account sanction or durable IP ban, and invasive device fingerprinting remains excluded.

## Decision summary

1. **Railway and Hetzner remain Prototype Hosting, not public-launch protection.** Railway is suitable for wipeable HTTP services, but its documented protection stops at layer 4 and below, its public edge has no UDP, and ordinary paid support does not have an incident response objective. Hetzner gives the temporary Map VM free network DDoS filtering and a configurable firewall, but no UDP load balancer, no WAF, no published customer-facing attack diagnostics or mitigation guarantee, and the customer operates and monitors the VM.
2. **Closed Beta and the public MVP should use the AWS edge, but not Shield Advanced.** Put the Public Site and every public HTTP/WebSocket entry point behind CloudFront, AWS WAF and Shield Standard, with origins unavailable directly from the internet. Put ENet/UDP behind an AWS Global Accelerator **standard accelerator** and a multi-AZ Network Load Balancer, using a listener/target-group mapping for each admitted Map endpoint. Phase 5 must prove that this mapping preserves the game's single-authority admission and drain semantics.
3. **Shield Advanced is outside the accepted envelope.** Its base fee is US$3,000/month with a one-year commitment, before its data-transfer usage and the AWS support needed to use the Shield Response Team. It therefore cannot be a launch dependency under a EUR 1,200 monthly ceiling. Shield Standard has no specialist response team or DDoS cost-protection promise; the Launch Owner must be able to stop admissions, fail mutations closed, communicate externally and tolerate an attack that exceeds automatic mitigation.
4. **Subscribe the production AWS account to Business Support+.** It supplies 24/7 phone, web and chat access with less-than-30-minute human engagement for a business-critical system-down case. At the accepted AWS spend it costs 9% of monthly AWS charges, above the US$29 minimum, and fits the ceiling if included in the cost gate.
5. **Make attack evidence a release gate, not an assumption.** Before persistent progression starts, capture current vendor terms, quota approvals, an AWS Pricing Calculator estimate, WAF/flow/application telemetry, controlled overload results, origin-bypass tests, a support escalation rehearsal and written AWS confirmation of the exact Global Accelerator/NLB UDP design. Do not treat a product-page “DDoS protection” badge as proof of the game's supported envelope.

## Vendor findings

### Railway: inexpensive HTTP edge with a deliberate ceiling

Railway's current public-network specification says its Metal infrastructure mitigates attacks at layer 4 and below, but explicitly says it does not provide application-layer protection and recommends placing Cloudflare alongside Railway when WAF functionality is required. The public edge accepts HTTPS/HTTP2 and raw TCP proxy traffic; public UDP is not offered. Its published domain limits are approximately 11,000 HTTP requests/s, 10,000 concurrent connections and 10,000 requests per connection. [Railway public-network specifications and limits](https://docs.railway.com/networking/public-networking/specs-and-limits) [Railway public networking](https://docs.railway.com/public-networking)

That leaves three material gaps for Prototype Hosting:

- The Public Site, Account Portal/API and Nakama HTTP/WebSocket handshake are exposed to request floods and expensive valid-looking work unless the application supplies endpoint-specific limits or an external WAF is added.
- ENet/UDP cannot terminate at Railway's public edge, which is why the accepted topology places the temporary Map endpoint on Hetzner.
- Railway publishes no customer contract for per-attack thresholds, mitigation time, event notification, attack detail or cost indemnity on Hobby/Pro.

Railway does expose useful prototype evidence. HTTP logs include request ID, method, path, status, source IP, edge region, request/response byte counts and timing; Hobby retains logs for seven days and Pro for 30 days. It captures CPU, memory, disk and aggregate network metrics for up to 30 days, while explicitly leaving application latency, errors and business metrics to the application or an OpenTelemetry destination. Logging is capped at 500 lines/s per replica, after which lines are dropped. [Railway logs](https://docs.railway.com/observability/logs) [Railway metrics](https://docs.railway.com/observability/metrics)

The published commercial envelope confirms this is not an incident-response vendor for this project. Hobby is US$5/month and Pro US$20/month before usage; current resource rates are US$10/GB-month RAM, US$20/vCPU-month, US$0.05/GB egress and US$0.15/GB-month volume storage. Hobby receives community support without a guaranteed response. Pro receives direct help “usually within 72 hours,” without SLOs. A one-hour, 24/7 P1 acknowledgement exists only for Business Class, whose eligibility begins at US$5,000/month—more than the entire launch ceiling. [Railway plans and pricing](https://docs.railway.com/pricing/plans) [Railway support](https://docs.railway.com/platform/support)

Railway cost controls are not attack protection. A hard usage limit takes every workload offline when reached; it can cap financial loss during a flood, but using it as the first defensive line would turn attacker-generated spend into an outage. Use soft budget alerts and service-level shedding first; retain a hard limit only as the last financial circuit breaker for wipeable Prototype Hosting. [Railway cost control](https://docs.railway.com/pricing/cost-control)

**Prototype conclusion:** a small invited group may use Railway with application rate limits and the accepted wipe allowance. Before any Railway URL is broadly publicized, place its HTTP surfaces behind an independently contracted WAF/CDN or move that gate to AWS. Railway is not evidence for the Closed Beta/public-MVP DDoS envelope.

### Hetzner: useful free volumetric filtering, but the Map VM remains exposed

Hetzner documents continuously active DDoS recognition that analyzes traffic and automatically filters malicious traffic before it reaches customer systems. Its Cloud product page describes large-scale DDoS protection as included without charge. It also states that the customer—not Hetzner—owns Cloud Server management, maintenance, security and VM monitoring. [Hetzner technical and organizational measures](https://docs.hetzner.com/general/security-and-identify/technical-and-organizational-measures/) [Hetzner Cloud](https://www.hetzner.com/cloud/)

The free stateful Cloud Firewall can allow only required UDP game ports and tightly scoped administration paths. Documented limits are five firewalls per server, 500 effective rules per firewall, 80,000 active concurrent connections and 10,000 new connections/s per server. The rules support UDP, TCP, ICMP, ESP and GRE; unmatched inbound traffic is implicitly dropped. [Hetzner Cloud Firewall overview](https://docs.hetzner.com/cloud/firewalls/overview/) [Hetzner Cloud Firewall FAQ](https://docs.hetzner.com/cloud/firewalls/faq/)

Hetzner's managed Cloud Load Balancer cannot protect or distribute ENet/UDP: it supports TCP, HTTP and HTTPS only. It also keeps no individual request logs for customers. Therefore the Prototype Map VM's public IP and UDP port remain directly reachable, and all application-aware validation, token buckets, packet-size bounds, malformed-packet counters and session/admission checks must execute on the host. [Hetzner Load Balancer FAQ](https://docs.hetzner.com/networking/load-balancers/faq/)

Hetzner publishes 24/7 Cloud ticket availability and says its data centers have 24/7 technical staff, while specialized departments work normal business hours. It does not publish a DDoS-specific response objective, a mitigation capacity committed to an individual Cloud Server, a customer attack dashboard, a named response team, automatic cost protection or a promise that the public IP will remain routed during every attack. [Hetzner support opening hours](https://docs.hetzner.com/general/infrastructure-and-availability/support-team-opening-hours/) [Hetzner technical and organizational measures](https://docs.hetzner.com/general/security-and-identify/technical-and-organizational-measures/)

Hetzner is cost-effective for the temporary endpoint. Current post-15-June-2026 German list prices start at EUR 5.49/month before VAT and IPv4 for CX23; a CPX22 is EUR 19.49/month and a dedicated-vCPU CCX13 is EUR 42.99/month. EU Cloud Servers include at least 20 TB traffic, with excess traffic priced at EUR 1/TB. Exact instance selection remains load-test driven. [Hetzner 2026 price adjustment](https://docs.hetzner.com/general/infrastructure-and-availability/price-adjustment/) [Hetzner Cloud](https://www.hetzner.com/cloud/)

**Prototype conclusion:** use the Hetzner edge filtering and Cloud Firewall, but treat the Map VM as disposable and its public endpoint as unsupported under a serious application-aware UDP flood. Instrument the host, retain packet/byte/drop/CPU/queue/tick metrics, and have a one-action stop-admissions path. Do not represent it to testers as the public-launch protection model.

### AWS Frankfurt: the only accepted launch topology with composable edge controls

AWS Shield Standard is automatically included at no extra charge and protects common network- and transport-layer DDoS events for services including CloudFront, Route 53, EC2 and Elastic Load Balancing. AWS recommends moving both HTTP and non-HTTP ingress to globally distributed edge services; Global Accelerator accepts TCP and UDP and incorporates Shield Standard. [AWS Shield documentation](https://docs.aws.amazon.com/shield/) [AWS Global Accelerator and Route 53](https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/routing-to-global-accelerator.html) [AWS DDoS-resiliency guidance for Global Accelerator](https://docs.aws.amazon.com/whitepapers/latest/aws-best-practices-ddos-resiliency/protect-network-traffic-further-from-your-origin-using-aws-global-accelerator-bp1.html)

#### Public Site

Serve immutable site assets from a private S3 origin through CloudFront with Origin Access Control. This makes CloudFront the only public path and lets caching absorb demand without touching the application tier. The default CloudFront distribution quota is 250,000 requests/s and 150 Gbit/s, both increaseable, so quotas are unlikely to be the MVP constraint but must still be captured in the launch evidence. [CloudFront origin access control](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/private-content-restricting-access-to-origin.html) [CloudFront quotas](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/cloudfront-limits.html)

#### Account Portal/API and Nakama HTTP/WebSocket

Use CloudFront plus AWS WAF in front of a private Application Load Balancer VPC origin. CloudFront VPC origins can place the ALB in private subnets and make CloudFront the single entry point. If VPC origins prove incompatible with a required feature, restrict an internet-facing ALB to CloudFront's managed prefix list and a rotated secret origin header. [CloudFront VPC origins](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/private-content-vpc-origins.html) [Restricting ALB origin access](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/restrict-access-to-load-balancer.html)

AWS WAF supplies layer-7 managed rules, request/body-size bounds, rate-based rules and count/block/challenge actions before requests reach the application. Its default Regional web-ACL quota is 100,000 requests/s; CloudFront uses the CloudFront request quota. A web ACL can have ten rate-based rules, the minimum configurable rate is ten requests in the selected evaluation window, and one rate-based rule can track at most 10,000 unique IP addresses. The project must therefore preserve application-level per-account, per-email, per-session and operation-id controls instead of assuming IP-rate rules solve account abuse. [AWS WAF quotas](https://docs.aws.amazon.com/waf/latest/developerguide/limits.html) [AWS WAF rate-based rules](https://docs.aws.amazon.com/waf/latest/developerguide/waf-rule-statement-type-rate-based.html)

CloudFront supports WebSockets, but AWS WAF controls HTTP(S) web requests. Inference: WAF can protect the upgrade request and surrounding HTTP surface, but Nakama must bound messages, frequency, subscriptions and expensive realtime operations after the connection upgrades. CloudFront's WebSocket documentation requires a normal HTTP upgrade before the bidirectional connection persists. [CloudFront WebSockets](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/distribution-working-with.websockets.html) [How AWS WAF works](https://docs.aws.amazon.com/waf/latest/developerguide/how-aws-waf-works.html)

#### Public ENet/UDP Map endpoints

Use a Global Accelerator **standard accelerator** with a UDP listener in front of a multi-AZ Network Load Balancer. Network Load Balancers support UDP and maintain UDP flow state; UDP target groups always preserve the client IP. One NLB supports 50 listeners. At the fixed maximum of 500 admitted players and a 20-player Map Instance guarantee, the system needs at most 25 concurrently full Map Instances, leaving listener space for maintenance or dual-stack evolution. [Global Accelerator standard listeners](https://docs.aws.amazon.com/global-accelerator/latest/dg/about-listeners.html) [Network Load Balancer target groups](https://docs.aws.amazon.com/elasticloadbalancing/latest/network/load-balancer-target-groups.html) [Network Load Balancer quotas](https://docs.aws.amazon.com/elasticloadbalancing/latest/network/load-balancer-limits.html)

The admission service should publish one accelerator IP/port mapping per Map Instance. Each NLB UDP listener forwards only to that instance's single target group/port. The existing five-second lease, twenty-second authority expiry and drain lifecycle remain the source of truth; load-balancer health does not grant gameplay authority. This design avoids Global Accelerator choosing an arbitrary Map host while retaining its edge ingress and health-aware standard-accelerator protections. Phase 5 must demonstrate listener update propagation, connection behavior during drain, source-address preservation, endpoint fencing and the interaction between NLB health and Map Instance identity before the pattern becomes a Closed Beta commitment.

AWS offers Global Accelerator custom routing specifically for deterministic game-session-to-EC2 port mappings, but it is a poor default here: it performs no health checks or failover, lacks CloudFormation support, and cannot be protected by Shield Advanced if the future risk posture changes. The standard-accelerator/NLB listener pattern retains infrastructure-as-code and the upgrade path. [Custom-routing restrictions](https://docs.aws.amazon.com/global-accelerator/latest/dg/about-custom-routing-guidelines.html) [Shield Advanced supported resources](https://docs.aws.amazon.com/waf/latest/developerguide/ddos-protections-by-resource-type.html)

Neither WAF nor a network firewall understands valid ENet gameplay. Before allocating connection or simulation state, Map servers must cheaply reject wrong protocol versions, oversized/malformed datagrams, invalid or replayed admission credentials and packets outside the connection sequence. Apply short-lived token buckets by admission/session first and source IP/prefix as one supporting signal. Saturation stops new admissions and protects existing authenticated sessions; it does not reduce the 20 Hz simulation rate or durability guarantees.

## Telemetry and attack detection

### Required launch telemetry

| Surface | Minimum evidence | Important limitation |
| --- | --- | --- |
| Public Site / Portal / API | CloudFront request, error, cache and origin metrics; redacted/filtered WAF logs; WAF allowed/blocked/count/challenge metrics; ALB target latency/errors; application operation outcomes | WAF logs contain potentially personal source/request data and must follow the approved 30/90-day retention split and redaction policy. |
| Nakama WebSocket | Upgrade success/failure and WAF disposition; open sockets; messages/bytes per session; invalid messages; subscription fanout; command latency and rejection | WAF sees HTTP(S) requests, not the full semantic workload of an established socket. |
| ENet/UDP | Global Accelerator and NLB flow/byte/target metrics; VPC Flow Logs with protocol, source/destination, packets, bytes and action; host packet/drop/malformed/replay/admission counters; per-client bandwidth; tick debt | Traditional NLB access logs contain TLS requests only, not UDP. VPC Flow Logs are aggregated, metadata is best effort, and capture can be skipped under internal capacity pressure. |
| Vendor event | AWS Health/Support case, Shield event summary where available, timestamps of mitigation symptoms, resource IDs and status-page incident | Shield Advanced's detailed `DDoSDetected`, bits/s, packets/s, request/s and top-contributor metrics are not part of the Standard entitlement. |

AWS WAF supports request sampling plus logging with field redaction and filtering. VPC Flow Logs record 5-tuples, packets, bytes and allow/reject action. Traditional NLB access logs are TLS-only and best-effort, so UDP evidence must come from VPC and application telemetry. [AWS WAF data protection and logging](https://docs.aws.amazon.com/waf/latest/developerguide/waf-data-protection-and-logging.html) [VPC Flow Log records](https://docs.aws.amazon.com/vpc/latest/userguide/flow-log-records.html) [NLB access logs](https://docs.aws.amazon.com/elasticloadbalancing/latest/network/load-balancer-access-logs.html)

The Launch Owner should page on a composite signal, not a source-IP threshold: edge traffic/denies or packets/bytes rise, healthy-session success or application health falls, capacity/tick/checkpoint headroom approaches its boundary, or a vendor event appears. A source address can trigger an expiring WAF challenge, rate action or network token bucket; it never becomes an account sanction, permanent IP ban or proof of identity.

## Escalation and support envelope

### Railway

- Hobby: community only, no guaranteed response.
- Pro: direct Central Station support, usually within 72 hours, no SLO.
- One-hour 24/7 P1 acknowledgement: Business Class at a minimum US$5,000/month commitment, outside scope.
- Runbook: preserve project, service, deployment and request IDs; check Railway status; stop public promotion or move the prototype surface; do not wait for Railway support to restore a public promise.

### Hetzner

- Submit a Cloud support ticket at any hour with the project/server/IP, UTC window, protocol/port, packet and bandwidth graphs, application impact and captures containing headers only where lawful and necessary.
- Data-center technical staff operate 24/7; specialized teams may respond in business hours. No published DDoS response objective supports a player promise.
- Runbook: stop allocations, retain the already-admitted sessions only while tick/durability headroom remains, publish external status, and recreate the disposable endpoint if needed. Do not expect the vendor to debug ENet or host firewall policy.

### AWS

- Business Support+ provides 24/7 expert access and less-than-30-minute human engagement for a business-critical system-down case. Pricing is the greater of US$29/account-month or 9% of the first US$10,000 of monthly AWS charges. At the accepted infrastructure range, model 9%, not the minimum. [AWS Support plans](https://docs.aws.amazon.com/awssupport/latest/user/aws-support-plans.html) [AWS Support pricing](https://aws.amazon.com/premiumsupport/pricing/)
- Basic/Standard Shield does not provide the Shield Response Team. Open a business-critical support case with affected ARNs, accelerator/NLB/CloudFront/WAF identifiers, UTC onset, health and traffic graphs, WAF/flow-log pointers, actions already taken and an explicitly authorized contact.
- Shield Advanced would add detailed attack visibility, automatic application-layer mitigation, health-based detection, SRT access and possible DDoS cost credits. However it costs US$3,000/month, requires a one-year commitment, charges additional Shield data transfer out, and requires eligible paid support for SRT use. It alone exceeds the project ceiling and is rejected for the MVP. [Shield Advanced capabilities](https://docs.aws.amazon.com/waf/latest/developerguide/ddos-advanced-summary-capabilities.html) [Shield pricing](https://aws.amazon.com/shield/pricing/)

## Cost fit

The protection stack is usage-sensitive, so launch approval needs a dated AWS Pricing Calculator export based on measured Phase 5 traffic rather than a static estimate. Current public prices establish the order of magnitude:

- Shield Standard: no additional fee.
- AWS WAF: US$5/web ACL-month, US$1/rule-month and US$0.60/million inspected requests for the ordinary features used here; CAPTCHA, Bot Control, extra inspection and log volume cost more. A simple ACL with one managed group and several custom/rate rules is tens, not thousands, of dollars at MVP traffic. [AWS WAF pricing](https://aws.amazon.com/waf/pricing/)
- Global Accelerator: US$0.025/hour (about US$18/30-day month), plus a dominant-direction Data Transfer Premium of US$0.015/GB for Europe-to-Europe traffic, ordinary endpoint transfer and public IPv4 charges. [Global Accelerator pricing](https://aws.amazon.com/global-accelerator/pricing/)
- Network Load Balancer: hourly plus NLCU usage. For UDP, one NLCU covers the highest of 400 new flows/s, 50,000 active flows/minute or 1 GB/hour. Use the Frankfurt rate in the calculator and measured bytes/flows; do not copy the US pricing example. [Elastic Load Balancing pricing](https://aws.amazon.com/elasticloadbalancing/pricing/)
- Business Support+: 9% of the expected AWS bill at this scale.
- Shield Advanced: at least US$3,000/month plus transfer and support, rejected.

Attack traffic can still create WAF, logging, load-balancing and transfer cost. Configure the accepted 50/75/90% forecast alerts, AWS Budgets/anomaly alerts and per-service telemetry budgets. Automated shedding must stop expensive application work before the overall account budget circuit breaker; it may never silently weaken persistence, lower tick rate or turn a source threshold into a sanction.

## Minimum Closed Beta/public-launch evidence

The Release Gate must contain all of the following dated evidence:

1. **Vendor and contract capture:** current Railway, Hetzner and AWS protection/support pages; signed DPAs; subprocessors; region/data-path inventory; AWS Business Support+ enrollment; named vendor status and support URLs.
2. **AWS architecture confirmation:** a written AWS Support response confirming Shield Standard coverage and the escalation path for CloudFront/WAF and the exact Global Accelerator-standard-to-NLB UDP design in `eu-central-1`. Ask specifically about volumetric UDP mitigation, origin IP exposure, NLB scaling/prewarming or capacity reservation, telemetry available without Shield Advanced, and whether any expected ENet pattern conflicts with mitigation heuristics.
3. **Quota evidence:** exported Service Quotas for CloudFront, WAF, Global Accelerator, NLB, Elastic IPs, targets and logging destinations, with increase requests closed before the rehearsal. Global Accelerator defaults include 20 standard accelerators/account, 10 listeners/accelerator and ten port ranges/listener; NLB allows 50 listeners. [Global Accelerator quotas](https://docs.aws.amazon.com/general/latest/gr/global_accelerator.html) [NLB quotas](https://docs.aws.amazon.com/elasticloadbalancing/latest/network/load-balancer-limits.html)
4. **Origin isolation proof:** direct S3 and application-origin access fails; only CloudFront reaches the Public Site/Portal/API/Nakama origin; databases and administrative APIs remain private; Map security groups admit only the selected edge/load-balancer path and health checks.
5. **Controlled overload rehearsal:** do not perform an unsolicited DDoS test. With vendor-approved load generation, prove cache behavior, WAF rate/count/challenge rules, auth/recovery generic responses, WebSocket message limits, invalid/replayed admission rejection, malformed/oversized UDP rejection, stop-admissions behavior, one-host-loss capacity and no sustained tick debt. Record false positives for shared NAT, IPv6 privacy addresses and legitimate reconnect bursts.
6. **Telemetry proof:** dashboards and test alerts correlate edge request/flow identifiers to bounded application events; WAF logs are redacted; UDP evidence combines flow and host metrics; log loss/cardinality/cost is measured; retention expires as approved.
7. **Escalation rehearsal:** open and close a non-urgent AWS support case using the production contact path; rehearse the critical-case template without falsely declaring an incident; verify MFA/break-glass access, external status publication, role ownership and an out-of-band vendor credential path.
8. **Financial attack scenario:** calculator exports for normal, peak and recovery traffic plus a synthetic request/UDP-flood cost sensitivity. Include WAF requests/logs, CloudFront, Global Accelerator, NLB NLCUs, EC2 egress, support and taxes/exchange assumptions. If the compliant forecast exceeds EUR 1,200/month or EUR 15,000 rolling annual before VAT, delay or reduce admitted capacity; do not remove safety controls.

## Residual risks and explicit non-promises

- No vendor promises that every DDoS event will be absorbed. A sufficiently large or application-valid flood can still deny service.
- Shield Standard provides automatic mitigation, not an SRT, proactive engagement, detailed Shield Advanced metrics or DDoS bill credits.
- The standard-accelerator/NLB per-Map-listener design is an evidence-backed proposal, not yet a proven compatibility fact. Phase 5 must validate it against Map Admissions, ENet and instance fencing.
- WAF does not understand authenticated Nakama or gameplay semantics; application limits remain authoritative.
- UDP source addresses can be spoofed and many legitimate players can share an address. IP/prefix controls are temporary, coarse traffic signals only.
- The solo project makes no 24/7 human-response or public SLA promise. When safe operation cannot be maintained, the correct response is to stop new admissions and state-changing work, keep the externally hosted status/support path available, preserve evidence, and restore deliberately.

## Recommended acceptance statement

Prototype Hosting accepts Railway's documented layer-4 edge and Hetzner's free DDoS filtering only as wipeable test conveniences, with no public-launch availability claim. Persistent Hosting uses CloudFront + WAF + Shield Standard for every web surface and a Phase-5-proven Global Accelerator standard + multi-AZ NLB path for ENet/UDP. Business Support+ is mandatory; Shield Advanced is rejected as incompatible with the budget. The public gate opens only after origin isolation, quota, controlled overload, telemetry, escalation and attack-cost evidence pass. All automated source controls expire and remain operational traffic handling—not player sanctions, identity proof, permanent IP bans or device fingerprinting.
