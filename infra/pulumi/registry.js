const k8s = require("@pulumi/kubernetes")

const REGISTRY = "ghcr.io"
const OWNER = "boyism80"
const REPOSITORY = `${OWNER}/fb/data`
const SECRET_NAME = "ghcr-pull"

function basicAuth() {
    const token = process.env.GHCR_PULL_TOKEN
    if (!token)
        throw new Error("GHCR_PULL_TOKEN is empty. Set it to a token with read:packages.")

    return Buffer.from(`${OWNER}:${token}`).toString("base64")
}

function setup(namespace) {
    const secret = new k8s.core.v1.Secret(SECRET_NAME, {
        metadata: { name: SECRET_NAME, namespace: namespace.metadata.name },
        type: "kubernetes.io/dockerconfigjson",
        stringData: {
            ".dockerconfigjson": JSON.stringify({ auths: { [REGISTRY]: { auth: basicAuth() } } }),
        },
    })

    return [secret]
}

async function check() {
    const grant = await fetch(`https://${REGISTRY}/token?service=${REGISTRY}&scope=repository:${REPOSITORY}:pull`, {
        headers: { Authorization: `Basic ${basicAuth()}` },
    })
    if (!grant.ok)
        throw new Error(`${REGISTRY} refused GHCR_PULL_TOKEN (${grant.status}).`)

    const { token } = await grant.json()
    const manifest = await fetch(`https://${REGISTRY}/v2/${REPOSITORY}/manifests/latest`, {
        method: "HEAD",
        headers: {
            Authorization: `Bearer ${token}`,
            Accept: "application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.v2+json",
        },
    })
    if (!manifest.ok)
        throw new Error(`GHCR_PULL_TOKEN cannot pull ${REPOSITORY} (${manifest.status}).`)
}

module.exports = { imagePullSecrets: [{ name: SECRET_NAME }], setup }

if (require.main === module) {
    check().then(() => console.log("GHCR_PULL_TOKEN can pull images."), error => {
        console.error(error.message)
        process.exit(1)
    })
}
