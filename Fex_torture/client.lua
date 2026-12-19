local FEXCBS = {}
local model, dict = joaat('prop_torture_ch_01'), 'fex_chair'
local ox = GetResourceState('ox_target') == 'started'
local objects, effects = {}, {}
local current, opening
local test, loading
local npcDict = 'missfbi3_electrocute'
local backupDict = 'amb@prop_human_seat_chair@male@generic@base'
local npcModel = joaat('a_m_m_business_01')
function FEXCBS.notice(msg)
    lib.notify({title = 'FEX', description = msg, type = 'error'})
end

function FEXCBS.request(i, action, value)
                              local result = lib.callback.await('FEXCBS:chair', false, i, action, value)
    if not result then FEXCBS.notice('Chair or player unavailable.') end
    return result
end

local function showActions(id, options)
    lib.registerContext({id = id, title = 'FEX', options = options})
    lib.showContext(id)
    -- lib.registerContext({id = id, title = 'FEX', options = options})
end

function FEXCBS.open(i)
    if i == 0 then return FEXCBS.testMenu() end
    if current or opening then return end
    opening = true
    local data = FEXCBS.request(i, 'open')
                   opening = false
    if not data or current or not objects[i] then return end
    if data.busy then return FEXCBS.notice('Chair in use.') end
    if data.occupied then
                 showActions('FEXCBS_kill', {{
            title = 'Kill', icon = 'bolt',
            onSelect = function() FEXCBS.request(i, 'kill', data.token) end
        }})
    elseif #data.options > 0 then
        local options = {}
        for _,entry in ipairs(data.options) do
            local cid = entry.value
            options[#options+1] = {
                title = tostring(cid), icon = 'user',
                onSelect = function() FEXCBS.request(i, 'seat', cid) end
            }
        end
        showActions('FEXCBS_seat', options)
    else
              FEXCBS.notice('No one near you')
    end
end

local battery = joaat('prop_torture_01')
local tie = joaat('prop_ld_cable_tie_01')
local equipment, zones, rigs = {}, {}, {}

local function prop(hash, pos, yaw, solid)
    local obj = CreateObjectNoOffset(hash, pos.x, pos.y, pos.z, false, false, false)
    if obj == 0 then return end
    SetEntityAsMissionEntity(obj, true, true)
    SetEntityHeading(obj, yaw)
    FreezeEntityPosition(obj, true)
    if not solid then SetEntityCollision(obj, false, false) end
    return obj
end

function FEXCBS.spawn(i, c)
    local low = GetModelDimensions(model)
    local obj = prop(model, vec3(c.x,c.y,c.z-low.z), c.w+180.0, true)
    if not obj then return end
    objects[i] = obj
    local offset = GetOffsetFromEntityInWorldCoords(obj, -0.51, 0.02, 0.0)
    equipment[i] = prop(battery, vec3(offset.x,offset.y,c.z+0.127), c.w+180.0, false)
    local function use() FEXCBS.open(i) end
    local center = c.xyz + vec3(0,0,0.69)
    local name = 'FEXCBS_chair_' .. i
    if ox then
        zones[i] = exports.ox_target:addBoxZone({
            coords = center, size = vec3(0.94,1.0,1.48), rotation = c.w,
            options = {{name = name, icon = 'fa-solid fa-bolt', label = 'Chair', distance = 2.2, onSelect = use}}
        })
    else
        zones[i] = name
        exports['qb-target']:AddBoxZone(name, center, 1.0, 0.94, {
            name = name, heading = c.w, minZ = c.z-0.05, maxZ = c.z+1.43
        }, {options = {{icon = 'fas fa-bolt', label = 'Chair', action = use}}, distance = 2.2})
    end
end

function FEXCBS.remove(i)
    if ox and GetResourceState('ox_target') == 'started' then
        exports.ox_target:removeZone(zones[i])
    elseif not ox and GetResourceState('qb-target') == 'started' then
        exports['qb-target']:RemoveZone(zones[i])
    end
    if equipment[i] then DeleteEntity(equipment[i]) end
    DeleteEntity(objects[i])
    equipment[i], zones[i], objects[i] = nil, nil, nil
end

local function clearRig(ped)
    for _,obj in pairs(rigs[ped].parts) do DeleteEntity(obj) end
    rigs[ped] = nil
end

local bones = {18905, 57005, 14201, 52301}
CreateThread(function()
    while true do
        if next(objects) then
            local me = GetEntityCoords(PlayerPedId())
            for _,player in ipairs(GetActivePlayers()) do
                local ped = GetPlayerPed(player)
                if ped ~= 0 and not rigs[ped] and #(me - GetEntityCoords(ped)) < 45 then
                                   local i = Player(GetPlayerServerId(player)).state.FEXCBS
                    if type(i) == 'number' and i > 0 and objects[i] and #(GetEntityCoords(ped)-FEX.COORDS[i].xyz)<1.6 then
                        lib.requestModel(tie, 5000)
                        local parts = {}
                                   for k in ipairs(bones) do
                            parts[k] = prop(tie, FEX.COORDS[i].xyz, 0.0, false)
                        end
                        rigs[ped] = {parts = parts, index = i, player = player}
                        SetModelAsNoLongerNeeded(tie)
                    end
                end
            end
        end
 for ped,r in pairs(rigs) do
            if not objects[r.index] or (r.player and (GetPlayerPed(r.player) ~= ped or Player(GetPlayerServerId(r.player)).state.FEXCBS ~= r.index)) then
                                clearRig(ped)
            end
        end
        Wait(next(rigs) and 150 or 450)
    end
end)

CreateThread(function()
    while true do
        for ped,r in pairs(rigs) do
            local c = FEX.COORDS[r.index]
            if DoesEntityExist(ped) and objects[r.index] and #(GetEntityCoords(ped)-c.xyz)<1.6 then
                SetEntityNoCollisionEntity(ped, objects[r.index], true)
                for k,obj in pairs(r.parts) do
                    local p = GetPedBoneCoords(ped, bones[k], 0.0,0.0,0.0)
                    local dz = k > 2 and 0.048 or 0.0
                    SetEntityCoordsNoOffset(obj, p.x,p.y,p.z+dz, false,false,false)
                    SetEntityRotation(obj, k <= 2 and 76.0 or 0.0, 0.0, c.w+180.0, 2, true)
                end
            else
                clearRig(ped)
            end
        end
        Wait(next(rigs) and 0 or 80)
    end
end)


CreateThread(function()
    if not ox and GetResourceState('qb-target') ~= 'started' then error('FEX requires ox_target or qb-target') end
    while true do
        local pos = GetEntityCoords(PlayerPedId())
        for i,c in ipairs(FEX.COORDS) do
            local d = #(pos - c.xyz)
            if d < 85 and not objects[i] then
                lib.requestModel(model, 10000)
                lib.requestModel(battery, 10000)
                FEXCBS.spawn(i, c)
                SetModelAsNoLongerNeeded(battery)
                SetModelAsNoLongerNeeded(model)
            elseif d > 100 and objects[i] then
                FEXCBS.remove(i)
            end
        end
        Wait(1000)
    end
end)

local function midpoint(ped, left, right)
    return (GetPedBoneCoords(ped,left,0.0,0.0,0.0) + GetPedBoneCoords(ped,right,0.0,0.0,0.0)) * 0.5
end

local function fitSeat(ped, i, fit)
    local now = GetGameTimer()
    if now < fit.nextCheck or not objects[i] then return end
    fit.nextCheck = now + 350
    local hips = midpoint(ped,58271,51826)
    local knees = midpoint(ped,63931,36864)
    local front = knees - hips
    local chair = objects[i]
    if front.x*front.x + front.y*front.y < 0.04 then return end
    if not fit.oriented then
        local axis = GetEntityForwardVector(chair)
        if i == 0 then
            local angle = math.deg(math.atan(-front.x,front.y))
            local turn = (FEX.COORDS[i].w-angle+180)%360-180
            if math.abs(turn) > 3 then
                SetEntityHeading(ped,(GetEntityHeading(ped)+turn)%360)
                fit.oriented = true
                return false
            end
        elseif front.x*axis.x + front.y*axis.y > 0.0 then
            SetEntityHeading(ped, (GetEntityHeading(ped)+180.0)%360)
        end
        fit.oriented = true
    end
    local target = GetOffsetFromEntityInWorldCoords(chair,0.0,0.084,0.148)
    local delta = target - hips
    if #delta > 0.008 and #delta < (i == 0 and 2.5 or 1.15) then
        local pos = GetEntityCoords(ped) + delta
        SetEntityCoordsNoOffset(ped,pos.x,pos.y,pos.z,true,true,true)
    end
    return #delta < 0.055 and math.abs(front.z) < 0.24
end

function FEXCBS.position(ped,i,c)
    ClearPedTasksImmediately(ped)
    SetCurrentPedWeapon(ped, joaat('WEAPON_UNARMED'), true)
    SetPedCanRagdoll(ped, false)
    local seat = GetOffsetFromEntityInWorldCoords(objects[i], 0.0, 0.084, 0.221)
    SetEntityNoCollisionEntity(ped, objects[i], true)
    SetEntityCoordsNoOffset(ped, seat.x, seat.y, seat.z, false, false, false)
    SetEntityHeading(ped, c.w)
    FreezeEntityPosition(ped, true)
    return {nextCheck = GetGameTimer()+450}
end

function FEXCBS.unseat(ped,c,ragdoll)
    ClearPedTasksImmediately(ped)
    FreezeEntityPosition(ped, false)
    SetPedCanRagdoll(ped, ragdoll)
    if #(GetEntityCoords(ped) - c.xyz) < 1.8 then
        local h = math.rad(c.w)
        SetEntityCoordsNoOffset(ped, c.x - math.sin(h)*1.12, c.y + math.cos(h)*1.12, c.z + 1.0, false, false, false)
    end
end

function FEXCBS.release(kill)
    local state = current
    current = nil
    if not state or not state.locked or not DoesEntityExist(state.ped) then return end
    local ped, c = state.ped, FEX.COORDS[state.i]
    StopGameplayCamShaking(true)
    FEXCBS.unseat(ped,c,state.ragdoll)
    RemoveAnimDict(dict)
    if kill and ped == PlayerPedId() then SetEntityHealth(ped, 0) end
end

RegisterNetEvent('FEXCBS:exit', function(key, kill)
    if source == 65535 and current and current.key == key then FEXCBS.release(kill) end
end)

RegisterNetEvent('FEXCBS:sit', function(i, key)
    if source ~= 65535 or current then return end
    local c, ped = FEX.COORDS[i], PlayerPedId()
    local state = {i = i, key = key, ped = ped, clip = 'fex_sit', ragdoll = CanPedRagdoll(ped)}
    current = state
    RequestAnimDict(dict)
    local limit = GetGameTimer() + 7000
    while current == state and not HasAnimDictLoaded(dict) and GetGameTimer() < limit do Wait(20) end
    if current ~= state then return end
    if not HasAnimDictLoaded(dict) or not objects[i] then
        current = nil
        return FEXCBS.notice('Chair assets unavailable.')
    end
    local fit = FEXCBS.position(ped,i,c)
    state.locked = true
    local last, nextPlay, sent = nil, 0, false
    while current == state do
        if PlayerPedId() ~= ped or IsEntityDead(ped) then FEXCBS.release(false) break end
        DisableAllControlActions(0)
        for _,id in ipairs({1,2,245,249}) do EnableControlAction(0,id,true) end
        if objects[i] then SetEntityNoCollisionEntity(ped, objects[i], true) end
        local playing = IsEntityPlayingAnim(ped, dict, state.clip, 3)
        if playing then fitSeat(ped, i, fit) end
        if state.clip ~= last or (not playing and GetGameTimer() > nextPlay) then
            TaskPlayAnim(ped, dict, state.clip, 8.0, -8.0, -1, 1, 0.0, false, false, false)
            last, nextPlay = state.clip, GetGameTimer() + 600
        elseif playing and not sent then
            sent = true
            TriggerServerEvent('FEXCBS:ready', key)
        end
        Wait(0)
    end
end)

RegisterNetEvent('FEXCBS:stop', function(id)
    if source == 65535 then effects[id] = nil end
end)

function FEXCBS.shock(id, i, npc)
    local c, start = FEX.COORDS[i], GetGameTimer()
    local mine = id == GetPlayerServerId(PlayerId())
    if mine and current then
        current.clip = 'fex_shock'
        ShakeGameplayCam('LARGE_EXPLOSION_SHAKE', 0.42)
    end
    effects[id] = start
    RequestNamedPtfxAsset('core')
    local pulse, update = 0, 0
    while effects[id] == start and GetGameTimer() - start < 5000 do
        local now, player = GetGameTimer(), npc and -1 or GetPlayerFromServerId(id)
        local ped = npc or player ~= -1 and GetPlayerPed(player) or 0
        local head = ped ~= 0 and GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0) or c.xyz + vec3(0,0,1.3)
        if now >= update then
            local delta = head - GetGameplayCamCoord()
            local yaw = math.rad(GetGameplayCamRot(2).z)
            local pan = (delta.x*math.cos(yaw) + delta.y*math.sin(yaw))/math.max(1.0,#delta)
            local gain = mine and 1.0 or math.max(0,1 - #(GetEntityCoords(PlayerPedId()) - head)/24)^2
            SendNUIMessage({id = id, gain = gain, pan = mine and 0 or pan, elapsed = now-start})
            update = now + 65
        end
        DrawLightWithRange(head.x,head.y,head.z+0.15,105,181,255,3.8,4.0+math.random()*4.0)
        if now >= pulse and HasNamedPtfxAssetLoaded('core') then
            for _,bone in ipairs({31086,18905,57005,14201,52301}) do
                local point = ped ~= 0 and GetPedBoneCoords(ped,bone,0.0,0.0,0.0) or head
                UseParticleFxAssetNextCall('core')
                StartParticleFxNonLoopedAtCoord('ent_dst_elec_fire_sp',point.x,point.y,point.z,0.0,0.0,0.0,0.68,false,false,false)
            end
            pulse = now + 180
        end
        Wait(0)
    end
    SendNUIMessage({id = id, stop = true})
    if effects[id] == start then effects[id] = nil end
    if not next(effects) then RemoveNamedPtfxAsset('core') end
end

RegisterNetEvent('FEXCBS:shock', function(id, i)
    if source == 65535 then FEXCBS.shock(id,i) end
end)



local function dropTest()
    local t = test
    if not t then return end
               test = nil
    effects[t.sound] = nil
    SendNUIMessage({id = t.sound, stop = true})
    if rigs[t.ped] then clearRig(t.ped) end
    if t.ped and DoesEntityExist(t.ped) then DeleteEntity(t.ped) end
    if objects[0] then FEXCBS.remove(0) end
               FEX.COORDS[0] = nil
    RemoveAnimDict(npcDict)
    RemoveAnimDict(backupDict)
    SetModelAsNoLongerNeeded(tie)
    if lib.getOpenContextMenu() == 'FEXCBS_test' then lib.hideContext(false) end
end

local function nearby(t)
    return t and test == t and objects[0] and DoesEntityExist(t.ped) and
        not IsEntityDead(t.ped) and not current and #(GetEntityCoords(PlayerPedId()) - t.c.xyz) < 3.2
end

local function startNpcClip(t, anim, clip)
    local ped = t.ped
    TaskPlayAnim(ped,anim,clip,8.0,-8.0,-1,1,1.0,false,false,false)
    SetPedKeepTask(ped,true)
end

local function npcPose(t, anim, clip)
    local ped = t.ped
    if not HasAnimDictLoaded(anim) then return false end
   local fit = FEXCBS.position(ped,0,t.c)
    SetEntityCollision(ped,false,true)
    startNpcClip(t,anim,clip)
    local deadline = GetGameTimer()+2100
    while test == t and DoesEntityExist(ped) and GetGameTimer() < deadline do
        SetEntityNoCollisionEntity(ped,objects[0],true)
 if IsEntityPlayingAnim(ped,anim,clip,3) and fitSeat(ped,0,fit) then
            t.fit, t.anim, t.clip = fit, anim, clip
            return true
        end
        Wait(0)
    end
    return false
end

local function seatNpc(t)
    if not nearby(t) or t.phase ~= 'idle' then return end
    t.phase = 'seating'
    CreateThread(function()
        if test ~= t then return end
        local ped = t.ped
    local ok = npcPose(t,npcDict,'clamp_wait_loop_victim')
        if not ok and test == t and DoesEntityExist(ped) then
        ok = npcPose(t,backupDict,'base')
        end
        if test ~= t then return end
        if not ok then
            dropTest()
            return FEXCBS.notice('The NPC could not sit. Try /testsystem sit on clear, level ground.')
             end
 t.phase = 'seated'
        local parts = {}
        for k in ipairs(bones) do
            parts[k] = prop(tie,t.c.xyz,0.0,false)
        end
        rigs[ped] = {parts = parts,index = 0}
        local retry = 0
        while test == t and (t.phase == 'seated' or t.phase == 'shock') do
            if not DoesEntityExist(ped) or IsEntityDead(ped) then dropTest() return end
            if t.phase == 'shock' and not t.shocking and HasAnimDictLoaded(npcDict) then
                      t.shocking = true
                t.anim,t.clip = npcDict,'electrocute_both_loop_victim'
                startNpcClip(t,t.anim,t.clip)
                      retry = GetGameTimer()+700
            end
            if GetGameTimer() > retry and not IsEntityPlayingAnim(ped,t.anim,t.clip,3) then
                if t.shocking then t.anim,t.clip = backupDict,'base' end
                
                startNpcClip(t,t.anim,t.clip)
                retry = GetGameTimer()+850
            end

                  fitSeat(ped,0,t.fit)
            SetEntityNoCollisionEntity(ped,objects[0],true)
            Wait(0)
        end
    end)
end


local function runNpc(t)
    if not nearby(t) or t.phase ~= 'seated' then return end
    t.phase = 'shock'
           CreateThread(function()
        if test ~= t then return end
        FEXCBS.shock(t.sound,0,t.ped)
               if test ~= t or not DoesEntityExist(t.ped) then return end
        t.phase = 'done'
        if rigs[t.ped] then clearRig(t.ped) end
        FEXCBS.unseat(t.ped,t.c,true)
                SetEntityCollision(t.ped,true,true)
        SetEntityInvincible(t.ped,false)
        SetEntityHealth(t.ped,0)
        Wait(8000)
        if test == t then dropTest() end
    end)
end

function FEXCBS.testMenu()
     local t = test
    if not nearby(t) or opening or t.phase == 'shock' then return end
          if t.phase == 'seating' then return FEXCBS.notice('The NPC is sitting down.') end
    local ready = t.phase == 'seated'
    showActions('FEXCBS_test', {{
             title = ready and 'Kill' or 'Seat NPC',
        icon = ready and 'bolt' or 'chair',
        onSelect = function()
            if ready then runNpc(t) else seatNpc(t) end
        end
    }})
end

local function spawnTest(autoSit)
    local me = PlayerPedId()
     local front = GetOffsetFromEntityInWorldCoords(me,0.0,1.8,0.0)
    local side = GetOffsetFromEntityInWorldCoords(me,1.05,1.8,0.0)
    local function floorAt(p)
        local found,z = GetGroundZFor_3dCoord(p.x,p.y,p.z+1.0,false)
               if found and math.abs(p.z-z)<2.0 then return z end
        return p.z-GetEntityHeightAboveGround(me)
    end
    local c = vec4(front.x,front.y,floorAt(front),(GetEntityHeading(me)+180.0)%360)
    local t = {c = c, sound = -GetGameTimer()-1, phase = 'idle'}
    test = t
    FEX.COORDS[0] = c
    FEXCBS.spawn(0,c)
    assert(objects[0])
    local ped = CreatePed(4,npcModel,side.x,side.y,floorAt(side)+1.0,c.w,false,false)
    assert(ped ~= 0)
    t.ped = ped

           SetEntityAsMissionEntity(ped,true,true)
    SetBlockingOfNonTemporaryEvents(ped,true)
    SetEntityInvincible(ped,true)
    TaskStandStill(ped,-1)
    if not autoSit then
        lib.notify({title = 'FEX', description = 'Target the chair and choose Seat NPC.'})
    end
    CreateThread(function()
        while test == t do
            if not DoesEntityExist(ped) or #(GetEntityCoords(PlayerPedId())-c.xyz) > 60 then
                dropTest()
                return
            end
            Wait(1000)
        end
    end)
    if autoSit then seatNpc(t) end
end

RegisterCommand('testsystem',function(_,args)


             if loading then return end
    if args[1] == 'off' then dropTest() return end
    if current or IsPedInAnyVehicle(PlayerPedId(),false) or IsEntityDead(PlayerPedId()) then
        return FEXCBS.notice('Stand on foot to start the test.')
    end
    loading = true
    dropTest()
    local hashes = {model,battery,npcModel,tie}
    local ok,err = pcall(function()
              for _,hash in ipairs(hashes) do lib.requestModel(hash,6000) end
        lib.requestAnimDict(backupDict,6000)
              
        pcall(lib.requestAnimDict,npcDict,4000)
        spawnTest(args[1] == 'sit')
    end)
    for _,hash in ipairs(hashes) do
        if hash ~= tie or not ok then SetModelAsNoLongerNeeded(hash) end
    end
    loading = false
    if not ok then
        dropTest()

        -- print(aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
        print('Fexx '..tostring(err))
        FEXCBS.notice('Try again if doesnt work then skip it ;')
    end
end,false)

AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    dropTest()
    FEXCBS.release(false)
    for ped in pairs(rigs) do clearRig(ped) end
    for i in pairs(objects) do FEXCBS.remove(i) end
end)
