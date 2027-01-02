import pathlib
S=pathlib.Path('/tmp/claude-1000/s/883586138682/scratchpad'); t=(S/'EC.old.luau').read_text()
def one(a,b):
    global t
    assert t.count(a)==1,(t.count(a),a); t=t.replace(a,b)
one('local function removeEnemy(\n','''-- (probe) What a part of a death costs, beside the frame labels.
function Tomb.T(name: string, f: any, ...: any): any
	local costs = require(game:GetService("ReplicatedStorage").GlobalShared.Utils.frameCosts) :: any
	local from = os.clock()
	local result = f(...)
	costs.Seconds[name] = (costs.Seconds[name] or 0) + os.clock() - from
	return result
end
local function removeEnemy(
''')
one('	Tomb.Banners.Remove(instanceId, if killerId','	Tomb.T("D.banners", Tomb.Banners.Remove, instanceId, if killerId')
one('and deathClip and canFall then startDeathClip(\n','and deathClip and canFall then Tomb.T("D.deathClip", startDeathClip,\n')
one('then startRagdoll(model, enemyData, killerPosition, cframe :: CFrame, launch)','then Tomb.T("D.ragdoll", startRagdoll, model, enemyData, killerPosition, cframe :: CFrame, launch)')
one('clipCorpse = Tomb.Topple(model,','clipCorpse = Tomb.T("D.topple", Tomb.Topple, model,')
one('			retireRig(model, (flashHighlights[instanceId] :: Highlight?) ~= nil)','			Tomb.T("D.retire", retireRig, model, (flashHighlights[instanceId] :: Highlight?) ~= nil)')
one('				EnemyImpacts.EmitOverkill(enemyData,','				Tomb.T("D.burst", EnemyImpacts.EmitOverkill, enemyData,')
one('				EnemyImpacts.EmitKill(enemyData,','				Tomb.T("D.kill", EnemyImpacts.EmitKill, enemyData,')
one('EnemyImpacts.EmitVanish(enemyData, chest, aim) end','Tomb.T("D.vanish", EnemyImpacts.EmitVanish, enemyData, chest, aim) end')
one('		EnemiesController.Creatures.Removed:Fire(instanceId, enemyData, at, killerId)','		Tomb.T("D.creatures", EnemiesController.Creatures.Removed.Fire, EnemiesController.Creatures.Removed, instanceId, enemyData, at, killerId)')
one('	EnemyWorldRef:Nuke(instanceId, entity)\n	return at','	Tomb.T("D.ecs", EnemyWorldRef.Nuke, EnemyWorldRef, instanceId, entity)\n	return at')
one('	local at = removeEnemy(instanceId, killerId, isOverkill, killerPosition, isMelt)','	local at = Tomb.T("D.TOTAL", removeEnemy, instanceId, killerId, isOverkill, killerPosition, isMelt)')
one('		EnemiesController.OnEnemyKilled:Fire(\n','		Tomb.T("D.heard", EnemiesController.OnEnemyKilled.Fire, EnemiesController.OnEnemyKilled,\n')
one('		playKillSounds(nearestData, nearestAt, from,','		Tomb.T("D.sounds", playKillSounds, nearestData, nearestAt, from,')
i=t.index('local function onKilled('); 
(S/'EC.new.luau').write_text(t)
m=(S/'Meter.old.luau').read_text(); m=m.replace('local TOP_LABELS = 14','local TOP_LABELS = 60').replace('local TOP_MAX_LABELS = 5','local TOP_MAX_LABELS = 30'); (S/'Meter.new.luau').write_text(m)
