const k8s = require("@pulumi/kubernetes")
const registry = require("./registry")

module.exports = {
    setup: function (namespace, conf, dependsOn) {
        const measurerConf = conf.measurer
        if (!measurerConf)
            return []

        const appLabels = { app: "measurer" }
        const daemonSet = new k8s.apps.v1.DaemonSet("measurer", {
            metadata: { name: "measurer", namespace: namespace.metadata.name },
            spec: {
                selector: { matchLabels: appLabels },
                template: {
                    metadata: { labels: appLabels },
                    spec: {
                        automountServiceAccountToken: false,
                        enableServiceLinks: false,
                        terminationGracePeriodSeconds: 1,
                        nodeSelector: { cpu: "epyc" },
                        imagePullSecrets: registry.imagePullSecrets,
                        containers: [{
                            name: "measurer",
                            image: "ghcr.io/boyism80/fb/measurer:latest",
                            imagePullPolicy: "Always",
                            securityContext: {
                                runAsNonRoot: true,
                                runAsUser: 1654,
                                allowPrivilegeEscalation: false,
                                readOnlyRootFilesystem: true,
                                capabilities: { drop: ["ALL"] },
                                seccompProfile: { type: "RuntimeDefault" }
                            },
                            resources: {
                                requests: { cpu: "250m", memory: "256Mi" },
                                limits: { cpu: `${measurerConf.cpu}`, memory: measurerConf.memory }
                            },
                            env: [
                                { name: "SCENE_SERVER", value: measurerConf.server },
                                { name: "SCENE_NAME", valueFrom: { fieldRef: { fieldPath: "spec.nodeName" } } },
                                { name: "SCENE_SLOTS", valueFrom: { resourceFieldRef: { resource: "limits.cpu" } } }
                            ],
                            volumeMounts: [{ name: "work", mountPath: "/tmp" }],
                        }],
                        volumes: [{ name: "work", emptyDir: {} }],
                    },
                },
            },
        }, { dependsOn: dependsOn })

        return [daemonSet]
    }
}
