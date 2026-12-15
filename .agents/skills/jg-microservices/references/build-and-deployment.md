# Build and deployment

## Continuous integration

Three rules (Jez Humble):

1. Integrate into mainline at least once a day.
2. Have an automated test suite that validates behavior.
3. Fixing a broken build is the top priority.

Use **trunk-based development**: avoid long-lived branches; hide unfinished work behind feature flags or keep branches under a day.

## Pipelines and artifacts

- Staged pipelines: fast checks first, slow tests later.
- **Build once:** one environment-agnostic artifact promoted from the first stage to production; environment differences come from external configuration.
- **Continuous delivery:** every validated commit is a release candidate (manual production step). **Continuous deployment:** production deployment is automatic after tests pass.

## Repository layout

| Layout | Guidance |
| --- | --- |
| One giant repo, one build | **Anti-pattern**: couples builds and releases. |
| Multirepo (preferred) | One repository and pipeline per service; reinforces boundaries and ownership. Frequent cross-repo changes signal wrong domain boundaries. |
| Monorepo | Fits small teams (< ~20 people) with collective ownership, or large companies with specialized tooling (Bazel, `CODEOWNERS`). **Atomic commits never imply atomic deployments.** |

## Physical topology

- A logical service runs as several instances behind load balancers, spread across availability zones or data centers.
- Instances of the *same* service share its logical database (read replicas to scale reads). On-premises, isolated logical databases may share a physical server; in the cloud prefer dedicated managed infrastructure per service.
- Topology (instance count, resources) varies per environment through configuration, never through a different artifact.

## Deployment principles

1. **Isolated execution:** each instance runs in its own isolated environment with bounded CPU/memory (no noisy neighbors).
2. **Automation:** provisioning, deployment and schema changes are automated.
3. **Infrastructure as code:** declarative and versioned (Terraform, Pulumi or equivalent).
4. **Zero-downtime deployment:** rolling upgrades or blue-green, enabling frequent releases during working hours.
5. **Desired state management:** the platform keeps the declared topology (auto-replace, autoscaling), combined with GitOps (e.g. Flux).

## Deployment options

| Option | Isolation | Efficiency | Guidance |
| --- | --- | --- | --- |
| Physical machines | Maximum | Low | Obsolete for microservices; packing several services breaks isolation. |
| Virtual machines | High | Moderate | Solid when automated in the cloud (autoscaling groups). |
| Containers | Good (stronger with Firecracker/Hyper-V isolation) | High | **Default self-managed choice**: best balance of cost, isolation and dev/prod parity when PaaS/FaaS does not fit. |
| Application containers (many apps in one runtime) | Low | High density | **Anti-pattern**: restricts technology and couples lifecycles. |
| PaaS | High | Very high productivity | Excellent if the architecture fits the platform's constraints. |
| FaaS / serverless | High (per invocation) | Pay per use, extreme autoscaling | Variable or event-driven loads. Map one function per service or per aggregate, hiding granularity externally. Watch time limits and downstream saturation. |

**Selection heuristic:** keep what already works; hand over as much operational control as possible to managed platforms (PaaS/FaaS) before taking on self-managed container orchestration.

## Kubernetes

- Core concepts: cluster with control plane, pod (service container + optional sidecars), service (stable endpoint), deployment (rolling updates, rollbacks, replicas).
- Ecosystem: Helm, operators, CRDs; Knative or OpenFaaS for FaaS-like models.
- **Warning:** Kubernetes is not an out-of-the-box platform; observability, mesh and security must be assembled. Avoid it for small teams or systems where it is over-engineering.

## Progressive delivery

Separate **deployment** (installing in production) from **release** (exposing to users) to reduce blast radius:

- **Blue-green:** two identical environments; verify green before switching all traffic.
- **Feature toggles:** turn features on/off at runtime without redeploying.
- **Canary release:** expose to a small share of traffic, monitor error metrics, widen gradually (automatable).
- **Parallel run:** send the same requests to old and new implementations and compare results without affecting the real response.

## Audit signals

- One pipeline building or deploying several services together; version numbers shared across services ("metaversion").
- Different artifacts per environment; configuration baked into images.
- Manual deployments, manual infrastructure, deployments only in maintenance windows.
- Multiple services in the same process, app server or container.
