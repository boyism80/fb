const pulumi = require("@pulumi/pulumi");
const k8s = require("@pulumi/kubernetes");
const { downloadBaseUrls } = require("./publish");
const registry = require("./registry")

module.exports = function () {

    return {
        setup: function (namespace, conf, dependsOn) {

            const resources = []
            let index = 0
            const ports = []
            const downloadUrls = downloadBaseUrls()
            for(const [worldName, worldConf] of Object.entries(conf.worlds)) {
                if (!worldConf.login) continue
                const config = {
                    id: 0,
                    name: `login-${worldName}`,
                    world: worldConf.id,
                    transfer_secret: conf.transfer_secret,
                    locale: conf.locale ?? "ko",
                    ip: conf.host,
                    port: worldConf.login.port,
                    thread: {
                        logic: 32,
                        io: 12
                    },
                    amqp: {
                        internal: {
                            ip: "rabbitmq-internal",
                            port: conf["unified-infra"].rabbitmq.internal.port.amqp.cluster,
                            uid: "fb",
                            pwd: "admin"
                        },
                        log: {
                            ip: "rabbitmq-log",
                            port: conf["unified-infra"].rabbitmq.log.port.amqp.cluster,
                            uid: "fb",
                            pwd: "admin"
                        }
                    },
                    internal: {
                        ip: "internal",
                        port: conf.internal.port.cluster
                    },
                    'transfer delay': 0,
                    'allow_foreign_name': false,
                    admin_mode: worldConf.login.admin_mode === true,
                    log: {
                        ip: `log-${worldName}`,
                        port: worldConf.log.port.cluster,
                        level: ["info", "warn", "fatal"]
                    },
                    init: {
                        map: 1,
                        position: [
                            { x: 6, y: 6 },
                            { x: 14, y: 6 },
                            { x: 6, y: 12 },
                            { x: 14, y: 12 }
                        ],
                        hp: {
                            base: 50,
                            range: 10
                        },
                        mp: {
                            base: 30,
                            range: 10
                        }
                    },
                    name_size: {
                        min: 2,
                        max: 256
                    },
                    pw_size: {
                        min: 4,
                        max: 16
                    },
                    http: {
                        max_concurrent: 128
                    }
                }


                const configMap = new k8s.core.v1.ConfigMap(`login-${worldName}`, {
                    metadata: { name: `login-${worldName}`, namespace: namespace.metadata.name },
                    data: {
                        "config.json": pulumi.output(downloadUrls.table).apply(table =>
                            JSON.stringify({ ...config, download: { table } })),
                    },
                })

                const statefulSet = new k8s.apps.v1.StatefulSet(`login-${worldName}`, {
                    metadata: {
                        name: `login-${worldName}`,
                        namespace: namespace.metadata.name,
                    },
                    spec: {
                        serviceName: "login",
                        replicas: 1,
                        selector: {
                            matchLabels: {
                                app: "login",
                            },
                        },
                        template: {
                            metadata: {
                                labels: {
                                    app: "login",
                                },
                            },
                            spec: {
                                affinity: {
                                    nodeAffinity: {
                                        preferredDuringSchedulingIgnoredDuringExecution: [{
                                            weight: 100,
                                            preference: {
                                                matchExpressions: [{
                                                    key: "cpu",
                                                    operator: "In",
                                                    values: ["epyc"]
                                                }]
                                            }
                                        }]
                                    }
                                },
                                imagePullSecrets: registry.imagePullSecrets,
                                containers: [
                                    {
                                        name: "login",
                                        image: "ghcr.io/boyism80/fb/login:latest",
                                        imagePullPolicy: "Always",
                                        securityContext: {
                                            capabilities: {
                                                add: ["SYS_PTRACE"]
                                            }
                                        },
                                        ports: [
                                            { containerPort: worldConf.login.port, name: `login-${index}` },
                                        ],
                                        startupProbe: {
                                            tcpSocket: {
                                                port: `login-${index}`
                                            },
                                            initialDelaySeconds: 10,
                                            periodSeconds: 5,
                                            failureThreshold: 30
                                        },
                                        readinessProbe: {
                                            tcpSocket: {
                                                port: `login-${index}`
                                            },
                                            periodSeconds: 5,
                                            timeoutSeconds: 3,
                                            failureThreshold: 3
                                        },
                                        livenessProbe: {
                                            tcpSocket: {
                                                port: `login-${index}`
                                            },
                                            periodSeconds: 10,
                                            timeoutSeconds: 3,
                                            failureThreshold: 3
                                        },
                                        command: ["./login"],
                                        args: ["-c", "config.json"],
                                        volumeMounts: [{
                                            name: "config-volume",
                                            mountPath: "/app/config.json",
                                            subPath: "config.json"
                                        }],
                                    },
                                ],
                                volumes: [{
                                    name: "config-volume",
                                    configMap: {
                                        name: configMap.metadata.name,
                                    },
                                }],
                            },
                        },
                    },
                }, { dependsOn: dependsOn })
                
                // Collect all resources
                resources.push(configMap)
                resources.push(statefulSet)

                ports.push({
                    name: `login-${worldName}`,
                    port: worldConf.login.port,
                    targetPort: `login-${index}`,
                    nodePort: worldConf.login.port 
                })

                index++
            }

            const service = new k8s.core.v1.Service('login', {
                metadata: {
                    name: 'login',
                    namespace: namespace.metadata.name,
                },
                spec: {
                    // Known issue: without externalTrafficPolicy Local, NodePort traffic is SNATed to a node IP,
                    // so password attempt limits see the node IP instead of the client IP.
                    type: "NodePort",
                    ports: ports,
                    selector: {
                        app: "login",
                    }
                },
            }, { dependsOn: dependsOn })
            
            resources.push(service)
            return resources
        }
    }
}()