const pulumi = require("@pulumi/pulumi")
const k8s = require("@pulumi/kubernetes")
const { downloadBaseUrls } = require("./publish")
const registry = require("./registry")

module.exports = {
    setup: function (namespace, conf, dependsOn) {

        const resources = []
        const webConf = conf.web
        const appLabels = { app: "web" }
        const config = {
            "Locale": conf.locale ?? "ko",
            "Logging": {
                "LogLevel": {
                    "Default": "Information",
                    "Microsoft.AspNetCore": "Warning"
                }
            },
            "ConnectionStrings": {
                "MySql": {}
            },
            "Redis": {},
            "RabbitMQ": {},
            "Log": {
                "Enabled": true,
                "ServerId": "0",
                "ServerName": "web"
            },
            "Protection": {
                "HealthPort": 8081
            }
        }

        if (conf["unified-infra"] && conf["unified-infra"].mysql && conf["unified-infra"].mysql.port) {
            const unifiedMysql = conf["unified-infra"].mysql
            if (unifiedMysql) {
                config.ConnectionStrings.MySql["unified"] = `Server=mysql-unified;Port=${unifiedMysql.port.cluster};User ID=fb; Password=admin; Database=fb; Maximum Pool Size=10; Connection Idle Timeout=60`
            }
        }

        config.ConnectionStrings.MySql["worlds"] = {}
        for(const [worldName, worldConf] of Object.entries(conf.worlds)) {
            const worldId = worldConf.id.toString()

            if (worldConf.mysql) {
                config.ConnectionStrings.MySql["worlds"][worldId] = {}

                if (worldConf.mysql.global) {
                    const globalMysql = worldConf.mysql.global
                    config.ConnectionStrings.MySql["worlds"][worldId]["global"] = `Server=mysql-${worldName}-global;Port=${globalMysql.port.cluster};User ID=fb; Password=admin; Database=fb; Maximum Pool Size=10; Connection Idle Timeout=60`
                }

                if (worldConf.mysql.data && Array.isArray(worldConf.mysql.data)) {
                    const dataArray = worldConf.mysql.data.map(mysqlConf =>
                        `Server=mysql-${worldName};Port=${mysqlConf.port.cluster};User ID=fb; Password=admin; Database=fb; Maximum Pool Size=10; Connection Idle Timeout=60`
                    )
                    if (dataArray.length > 0) {
                        config.ConnectionStrings.MySql["worlds"][worldId]["data"] = dataArray
                    }
                }
            }
        }

        if (conf["unified-infra"] && conf["unified-infra"].redis && conf["unified-infra"].redis.port) {
            const unifiedRedis = conf["unified-infra"].redis
            if (unifiedRedis) {
                config.Redis["unified"] = {
                    Host: `redis-unified`,
                    Port: unifiedRedis.port.cluster
                }
            }
        }

        config.Redis["worlds"] = {}
        for(const [worldName, worldConf] of Object.entries(conf.worlds)) {
            const worldId = worldConf.id.toString()

            if (worldConf.redis) {
                config.Redis["worlds"][worldId] = {}

                if (worldConf.redis.global) {
                    const globalRedis = worldConf.redis.global
                    config.Redis["worlds"][worldId]["global"] = {
                        Host: `redis-${worldName}`,
                        Port: globalRedis.port.cluster
                    }
                }

                if (worldConf.redis.data && Array.isArray(worldConf.redis.data)) {
                    const dataArray = worldConf.redis.data.map(redisConf => ({
                        Host: `redis-${worldName}`,
                        Port: redisConf.port.cluster
                    }))
                    if (dataArray.length > 0) {
                        config.Redis["worlds"][worldId]["data"] = dataArray
                    }
                }
            }
        }

        if (conf["unified-infra"] && conf["unified-infra"].rabbitmq) {
            config.RabbitMQ["Internal"] = {
                "Host": "rabbitmq-internal",
                "Port": conf["unified-infra"].rabbitmq.internal.port.amqp.cluster,
                "Uid": "fb",
                "Pwd": "admin"
            }
            config.RabbitMQ["Log"] = {
                "Host": "rabbitmq-log",
                "Port": conf["unified-infra"].rabbitmq.log.port.amqp.cluster,
                "Uid": "fb",
                "Pwd": "admin"
            }
        }

        const configMap = new k8s.core.v1.ConfigMap("web", {
            metadata: { name: "web", namespace: namespace.metadata.name },
            data: {
                "appsettings.k8s.json": pulumi.output(downloadBaseUrls().table).apply(table =>
                    JSON.stringify({ ...config, TablePublish: { DownloadBaseUrl: table } })),
            },
        })

        const daemonSet = new k8s.apps.v1.DaemonSet("web", {
            metadata: { name: "web", namespace: namespace.metadata.name },
            spec: {
                selector: { matchLabels: appLabels },
                template: {
                    metadata: { labels: appLabels },
                    spec: {
                        automountServiceAccountToken: false,
                        imagePullSecrets: registry.imagePullSecrets,
                        containers: [{
                            name: "web",
                            image: "ghcr.io/boyism80/fb/web:latest",
                            imagePullPolicy: "Always",
                            securityContext: {
                                runAsNonRoot: true,
                                runAsUser: 1654,
                                allowPrivilegeEscalation: false,
                                capabilities: { drop: ["ALL"] },
                                seccompProfile: { type: "RuntimeDefault" }
                            },
                            ports: [
                                { containerPort: 8080, name: "web" },
                                { containerPort: 8081, name: "health" }
                            ],
                            lifecycle: {
                                preStop: { exec: { command: ["sleep", "5"] } }
                            },
                            startupProbe: {
                                httpGet: { path: "/health/live", port: "health" },
                                initialDelaySeconds: 10,
                                periodSeconds: 5,
                                failureThreshold: 30
                            },
                            readinessProbe: {
                                httpGet: { path: "/health/ready", port: "health" },
                                periodSeconds: 5,
                                failureThreshold: 3
                            },
                            resources: {
                                requests: { cpu: "250m", memory: "256Mi" },
                                limits: { cpu: "2", memory: "1Gi" }
                            },
                            env: [
                                { name: "ASPNETCORE_ENVIRONMENT", value: "k8s" },
                                { name: "ASPNETCORE_HTTP_PORTS", value: "8080;8081" }
                            ],
                            volumeMounts: [{
                                name: "config-volume",
                                mountPath: "/app/appsettings.k8s.json",
                                subPath: "appsettings.k8s.json"
                            }],
                        }],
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

        const service = new k8s.core.v1.Service("web", {
            metadata: { name: "web", namespace: namespace.metadata.name },
            spec: {
                type: "NodePort",
                externalTrafficPolicy: "Local",
                ports: [{
                    name: "web",
                    port: webConf.port.cluster,
                    targetPort: "web",
                    protocol: "TCP",
                    nodePort: webConf.port.node
                }],
                selector: appLabels,
            },
        }, { dependsOn: dependsOn })

        resources.push(configMap)
        resources.push(daemonSet)
        resources.push(service)

        return resources
    }
}
