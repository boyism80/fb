const pulumi = require("@pulumi/pulumi");
const k8s = require("@pulumi/kubernetes");

module.exports = {
    setup: function (namespace, conf) {
        const resources = []
        
        // Create ServiceAccount for RabbitMQ
        const serviceAccount = new k8s.core.v1.ServiceAccount("rabbitmq-sa", {
            metadata: { 
                name: "rabbitmq", 
                namespace: namespace.metadata.name 
            }
        });
        
        // Create Role for K8s API access (required for peer discovery)
        const role = new k8s.rbac.v1.Role("rabbitmq-role", {
            metadata: { 
                name: "rabbitmq", 
                namespace: namespace.metadata.name 
            },
            rules: [
                {
                    apiGroups: [""],
                    resources: ["endpoints"],
                    verbs: ["get", "list", "watch"]
                },
                {
                    apiGroups: [""],
                    resources: ["events"],
                    verbs: ["create"]
                }
            ]
        });
        
        // Create RoleBinding
        const roleBinding = new k8s.rbac.v1.RoleBinding("rabbitmq-rolebinding", {
            metadata: { 
                name: "rabbitmq", 
                namespace: namespace.metadata.name 
            },
            subjects: [{
                kind: "ServiceAccount",
                name: serviceAccount.metadata.name,
                namespace: namespace.metadata.name
            }],
            roleRef: {
                kind: "Role",
                name: role.metadata.name,
                apiGroup: "rbac.authorization.k8s.io"
            }
        });
        
        resources.push(serviceAccount, role, roleBinding);
        
        // Process unified RabbitMQ instances
        if (conf["unified-infra"] && conf["unified-infra"].rabbitmq) {
            const unifiedRabbitMqConf = conf["unified-infra"].rabbitmq;
            for(const [type, typeConf] of Object.entries(unifiedRabbitMqConf)) {
                if (type !== "internal" && type !== "log")
                    continue
                
                const resourceName = `rabbitmq-${type}`
                const headlessServiceName = `${resourceName}-headless`
                const replicas = typeConf.replicas || 1
                const startupPolicy = type === "log"
                    ? `(rabbitmqctl await_startup --timeout 600 && rabbitmqctl set_policy --apply-to quorum_queues log-dead-letter '^fb\\.([0-9]+\\.)?log$' '{"dead-letter-exchange":"fb.log.dlx","delivery-limit":20}') &`
                    : ""
                
                // Create ConfigMap for RabbitMQ configuration
                const configMap = new k8s.core.v1.ConfigMap(`${resourceName}-config`, {
                    metadata: { name: `${resourceName}-config`, namespace: namespace.metadata.name },
                    data: {
                        "enabled_plugins": "[rabbitmq_management,rabbitmq_peer_discovery_k8s,rabbitmq_sharding].",
                        "rabbitmq.conf": `cluster_formation.peer_discovery_backend = rabbit_peer_discovery_k8s
cluster_formation.k8s.host = kubernetes.default.svc.cluster.local
cluster_formation.k8s.address_type = hostname
cluster_formation.k8s.service_name = ${headlessServiceName}
cluster_formation.node_cleanup.interval = 60
cluster_formation.node_cleanup.only_log_warning = true
cluster_partition_handling = autoheal
`,
                        "rabbitmq-env.conf": `# Limit Erlang VM scheduler threads to reduce CPU overhead
# +S N:M format: N schedulers, M online schedulers
# Limit to 8 schedulers to prevent excessive thread creation
# Note: Logical processors are limited via Kubernetes CPU resource limits
RABBITMQ_SERVER_ERL_ARGS="+S 8:8"
`
                    },
                })
                
                // Create headless service for StatefulSet
                const headlessService = new k8s.core.v1.Service(headlessServiceName, {
                    metadata: { 
                        name: headlessServiceName, 
                        namespace: namespace.metadata.name 
                    },
                    spec: {
                        clusterIP: "None",
                        // Peers must resolve each other while waiting for the last-stopped node on restart
                        publishNotReadyAddresses: true,
                        selector: { app: "rabbitmq", type: type },
                        ports: [
                            { name: "amqp", port: 5672, targetPort: 5672 },
                            { name: "management", port: 15672, targetPort: 15672 },
                            { name: "epmd", port: 4369, targetPort: 4369 },
                        ],
                    },
                }, { dependsOn: [configMap] });
                
                const statefulSet = new k8s.apps.v1.StatefulSet(resourceName, {
                    metadata: { name: resourceName, namespace: namespace.metadata.name },
                    spec: {
                        serviceName: headlessServiceName,
                        replicas: replicas,
                        selector: { matchLabels: { app: "rabbitmq", type: type } },
                        // OrderedReady deadlocks a full restart: pod-0 waits for peers that are never created
                        podManagementPolicy: "Parallel",
                        template: {
                            metadata: { labels: { app: "rabbitmq", type: type } },
                            spec: {
                                serviceAccountName: serviceAccount.metadata.name,
                                affinity: {
                                    nodeAffinity: {
                                        requiredDuringSchedulingIgnoredDuringExecution: {
                                            nodeSelectorTerms: [{
                                                matchExpressions: [{
                                                    key: "infra",
                                                    operator: "In",
                                                    values: ["true"]
                                                }]
                                            }]
                                        }
                                    }
                                },
                                initContainers: [{
                                    name: "chown-data",
                                    image: "busybox:1.36",
                                    command: ["sh", "-c", "chown -R 999:999 /var/lib/rabbitmq"],
                                    env: [
                                        { name: "MY_POD_NAME", valueFrom: { fieldRef: { fieldPath: "metadata.name" } } },
                                    ],
                                    volumeMounts: [
                                        { name: "data", mountPath: "/var/lib/rabbitmq", subPathExpr: "$(MY_POD_NAME)" }
                                    ],
                                }],
                                containers: [{
                                    name: "rabbitmq",
                                    image: "rabbitmq:4.0.2-management",
                                    ports: [
                                        { name: "amqp", containerPort: 5672 },
                                        { name: "management", containerPort: 15672 },
                                        { name: "epmd", containerPort: 4369 },
                                    ],
                                    env: [
                                        { name: "RABBITMQ_DEFAULT_USER", value: "fb" },
                                        { name: "RABBITMQ_DEFAULT_PASS", value: "admin" },
                                        { name: "RABBITMQ_ERLANG_COOKIE", value: "secret-cookie" },
                                        { name: "RABBITMQ_USE_LONGNAME", value: "true" },
                                        { name: "RABBITMQ_CTL_ERL_ARGS", value: "+S 1:1 +SDio 1 +A 1" },
                                        { name: "K8S_SERVICE_NAME", value: headlessServiceName },
                                        { name: "K8S_HOSTNAME_SUFFIX", value: pulumi.interpolate`.${headlessServiceName}.${namespace.metadata.name}.svc.cluster.local` },
                                        { name: "MY_POD_NAME", valueFrom: { fieldRef: { fieldPath: "metadata.name" } } },
                                        { name: "MY_POD_NAMESPACE", valueFrom: { fieldRef: { fieldPath: "metadata.namespace" } } },
                                    ],
                                    command: ["/bin/bash", "-c"],
                                    args: [pulumi.interpolate`
export RABBITMQ_NODENAME=rabbit@$MY_POD_NAME.${headlessServiceName}.$MY_POD_NAMESPACE.svc.cluster.local
export RABBITMQ_SERVER_ERL_ARGS="+S 8:8"
${startupPolicy}
exec docker-entrypoint.sh rabbitmq-server
`],
                                        volumeMounts: [
                                            { name: "config", mountPath: "/etc/rabbitmq" },
                                            { name: "data", mountPath: "/var/lib/rabbitmq", subPathExpr: "$(MY_POD_NAME)" }
                                        ],
                                        // The AMQP listener opens only after the node has joined the cluster;
                                        // diagnostics ping succeeds as soon as the Erlang VM is up
                                        readinessProbe: {
                                            tcpSocket: { port: "amqp" },
                                            initialDelaySeconds: 20,
                                            periodSeconds: 10,
                                            timeoutSeconds: 5,
                                        },
                                        livenessProbe: {
                                            exec: { command: ["rabbitmq-diagnostics", "ping"] },
                                            initialDelaySeconds: 60,
                                            periodSeconds: 30,
                                            timeoutSeconds: 10,
                                        },
                                    }],
                                    volumes: [
                                        {
                                            name: "config",
                                            configMap: { name: configMap.metadata.name }
                                        },
                                        {
                                            name: "data",
                                            hostPath: { path: `/mnt/fb/rabbitmq/${type}`, type: "DirectoryOrCreate" }
                                        }
                                    ]
                                }
                            }
                        },
                    }, { dependsOn: [headlessService, configMap, serviceAccount, roleBinding], deleteBeforeReplace: true })
                    
                    // Create ClusterIP service
                    const clusterIPService = new k8s.core.v1.Service(resourceName, {
                        metadata: { name: resourceName, namespace: namespace.metadata.name },
                        spec: {
                            type: "ClusterIP",
                            selector: { app: "rabbitmq", type: type },
                            ports: [
                                { name: "amqp", port: typeConf.port.amqp.cluster, targetPort: 5672 },
                                { name: "management", port: typeConf.port.management.cluster, targetPort: 15672 },
                            ],
                        },
                    }, { dependsOn: [statefulSet] });
                    
                    // Create NodePort service
                    const nodeportService = new k8s.core.v1.Service(`${resourceName}-nodeport`, {
                        metadata: { name: `${resourceName}-nodeport`, namespace: namespace.metadata.name },
                        spec: {
                            type: "NodePort",
                            selector: { app: "rabbitmq", type: type },
                            ports: [
                                {
                                    name: "amqp",
                                    port: typeConf.port.amqp.cluster,
                                    targetPort: 5672,
                                    nodePort: typeConf.port.amqp.node,
                                },
                                {
                                    name: "management",
                                    port: typeConf.port.management.cluster,
                                    targetPort: 15672,
                                    nodePort: typeConf.port.management.node,
                                },
                            ],
                        },
                    }, { dependsOn: [statefulSet] });
                    
                    resources.push(configMap, headlessService, statefulSet, clusterIPService, nodeportService)
                }
            }
        
        return resources
        }
    }