const pulumi = require("@pulumi/pulumi");
const k8s = require("@pulumi/kubernetes");
const mysql = require('./mysql')
const rabbitmq = require('./rabbitmq')
const redis = require('./redis')
const internal = require('./internal')
const wb = require('./write-back')
const gateway = require('./gateway')
const login = require('./login')
const game = require('./game')
const bot = require('./bot')
const adminTool = require('./admin-tool')
const log = require('./log')
const marketplace = require('./marketplace')
const web = require('./web')
const matchmaking = require('./matchmaking')
const crashWatch = require('./crash-watch')
const measurer = require('./measurer')
const nodePorts = require('./node-ports')
const registry = require('./registry')
const fs = require('fs');
const path = require('path')

const namespace = new k8s.core.v1.Namespace("fb-namespace", {
    metadata: {
        name: "fb",
    }
});

const filePath = path.join(__dirname, 'develop.json')
const content = fs.readFileSync(filePath, 'utf-8')
const conf = JSON.parse(content)
conf.host = new pulumi.Config().require('host')
nodePorts.check(conf)

// Filter out worlds with deploy === false
if (conf.worlds) {
    Object.keys(conf.worlds).forEach(worldName => {
        if (conf.worlds[worldName].deploy === false) {
            delete conf.worlds[worldName]
        }
    })
}


const registryResources = registry.setup(namespace)

// Setup mysql, redis, rabbitmq in parallel (no dependsOn between them)
const mysqlResources = mysql.setup(namespace, conf)
const redisResources = redis.setup(namespace, conf)
const rabbitmqResources = rabbitmq.setup(namespace, conf)

// Flatten all resources for dependsOn
const allInfraResources = [].concat(mysqlResources || [], redisResources || [], rabbitmqResources || [], registryResources)

// Setup internal, write-back, admin-tool, log, marketplace after mysql, redis, rabbitmq are ready
const internalResources = internal.setup(namespace, conf, allInfraResources)
const writeBackResources = wb.setup(namespace, conf, allInfraResources)
const adminToolResources = adminTool.setup(namespace, conf, allInfraResources)
const logResources = log.setup(namespace, conf, allInfraResources)
const marketplaceResources = marketplace.setup(namespace, conf, allInfraResources)
const webResources = web.setup(namespace, conf, allInfraResources)
const matchmakingResources = matchmaking.setup(namespace, conf, allInfraResources)

// Setup login, gateway, game after internal, marketplace, and matchmaking are ready
const allHttpResources = [].concat(internalResources || [], marketplaceResources || [], webResources || [], matchmakingResources || [])
const gatewayResources = gateway.setup(namespace, conf, allHttpResources)
const loginResources = login.setup(namespace, conf, allHttpResources)
const gameResources = game.setup(namespace, conf, allHttpResources)
crashWatch.setup(namespace, allInfraResources)
measurer.setup(namespace, conf, registryResources)
// bot.setup(namespace, conf, [].concat(gatewayResources || [], loginResources || [], gameResources || []))