<p align="center">
  <img src="assets/poecluster-logo.png" alt="PoeCluster" width="500">
</p>

PoeCluster guides you through setting up, checking, and recovering a K3s
cluster. Use it on one machine at a time to create the first manager, join
more managers or workers, or check the health of an existing installation.

[Start](#start) · [Plan your cluster](#plan-your-cluster) ·
[Installer choices](#installer-choices) · [Backups and recovery](#backups-and-recovery)

## Start

On the server you want to set up, run this as a normal user with sudo access:

```bash
bash <(curl -fsSL https://cyberpoe.uk/poecluster-latest)
```

The launcher downloads the latest stable release and opens the menu. If Git
is missing, it asks before installing it.

<p align="center">
  <img src="assets/poecluster-launch.png" alt="PoeCluster terminal banner in white and yellow" width="820">
</p>

To inspect the installer locally, clone the repository into a folder named
PoeCluster:

```bash
git clone https://github.com/cyberpoe-uk/PoeCluster.git PoeCluster
cd PoeCluster
./poecluster-bootstrap.sh --help
```

Run `./poecluster-bootstrap.sh --dry-run` to review intended changes. Some checks
can still read the node or query the cluster in this mode.

## Plan your cluster

For a new cluster, start with fresh Ubuntu Server 24.04 LTS nodes and a
stable address and unique hostname for each machine. The recommended profile
uses a shared API address for the managers, MetalLB addresses for applications,
Traefik for web traffic, and Longhorn for replicated storage.

**Example for a five-node lab**

| Nodes | Role |
| --- | --- |
| `node-01`, `node-02`, `node-03` | Managers that run the control plane and can also run apps |
| `node-04`, `node-05` | Workers that run apps |

Complete all three managers before relying on high availability. Reserve an
unused API address on the managers’ network and an application address range
outside DHCP. For Longhorn, plan a separate empty disk where possible and
enough storage for replicas. A fresh install stops if the node already has
K3s or Longhorn state that needs protecting.

## Installer choices

Choose **Recommended installation** for the guided defaults. Choose
**Advanced / custom installation** if you need to choose supported alternatives
such as shared NFS, K3s ServiceLB, or components you manage yourself.

<p align="center">
  <img src="assets/poecluster-options.png" alt="PoeCluster installer actions for creating, joining, validating and recovering a cluster" width="820">
</p>

- **Build a cluster.** Choose **Create new K3s cluster** on the first manager.
  On each additional manager, choose **Join existing cluster — manager** and
  provide the same API address and server token. Join the managers one at a time.
  Use **Join existing cluster — worker** on worker nodes.
- **Check an existing cluster.** Choose **Validate this node and cluster** for
  read-only checks. On a manager, you can also list your nodes with
  `sudo k3s kubectl get nodes`.
- **Fix a node’s configuration.** Choose **Repair safe local differences** and
  review the proposed changes before confirming.
- **Deploy from Git.** Once three managers are Ready, choose **Install or
  validate Argo CD** to set up or check the optional deployment interface.
  Connect your own repository in Argo CD.

Disk formatting, recovery, and restore require explicit confirmation. Review
the proposed action and the device or snapshot selected before proceeding.

## Backups and recovery

K3s etcd snapshots protect cluster objects such as deployments and secrets.
Copy important snapshots and the matching server token off the cluster. Keep
separate backups for files and databases stored in persistent volumes.

Use **Recover lost embedded-etcd quorum** for a surviving manager after quorum
loss. Use **Restore an embedded-etcd snapshot** when you need to return to a
chosen local snapshot. Both workflows guide you through checks and backup
steps before making changes.

Check the final health report after each action. For troubleshooting,
PoeCluster prints the log path under `/var/log/k3s-bootstrap/`. Remove tokens
and private addresses before sharing logs.

The installer screenshots were captured on the development system. They show
the menu without starting a cluster operation.

## Development

```bash
bash tests/test-functions.sh
bash tests/test-interaction.sh
```

See the [changelog](CHANGELOG.md) for release details.
