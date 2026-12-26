const fs = require('fs')
const path = require('path')

const MODEL_PATH = path.join(__dirname, '..', '..', 'include', 'fb', 'model', 'model.h')

function names() {
    const source = fs.readFileSync(MODEL_PATH, 'utf-8')
    const match = source.match(/enum class MAP_REGION\s*:\s*\w+\s*\{([^}]*)\}/)
    if (match === null) {
        throw new Error(`MAP_REGION is not defined in ${MODEL_PATH}`)
    }

    return [...match[1].matchAll(/(\w+)\s*=/g)].map(item => item[1])
}

function check(conf, regions = names()) {
    for (const [worldName, world] of Object.entries(conf.worlds || {})) {
        const owners = new Map()
        for (const [id, container] of Object.entries(world.game?.containers || {})) {
            const region = container.region
            if (region === undefined) {
                throw new Error(`Game server ${worldName}/${id} has no region`)
            }

            if (regions.includes(region) === false) {
                throw new Error(`Game server ${worldName}/${id} has an unknown region ${region}`)
            }

            if (owners.has(region)) {
                throw new Error(`Region ${region} of ${worldName} is used by both ${owners.get(region)} and ${id}`)
            }
            owners.set(region, id)
        }

        const missing = regions.filter(region => owners.has(region) === false)
        if (owners.size > 0 && missing.length > 0) {
            throw new Error(`No game server of ${worldName} has ${missing.join(', ')}`)
        }
    }
}

module.exports = { check, names }

if (require.main === module) {
    const conf = JSON.parse(fs.readFileSync(path.join(__dirname, 'develop.json'), 'utf-8'))
    check(conf)
    console.log('Every region has one game server.')
}
