local FEXCBS = {}
local chairs, seated, cooldown = {}, {}, {}
local qbx = GetResourceState('qbx_core') == 'started'
local qb = not qbx and exports['qb-core']:GetCoreObject()



AddEventHandler('onResourceStop', function(name)
    if name ~= GetCurrentResourceName() then return end
    for _,state in pairs(chairs) do FEXCBS.clear(state) end
end)


function FEXCBS.character(id)
    local p
    if qbx then p = exports.qbx_core:GetPlayer(id) else p = qb.Functions.GetPlayer(id) end
    if not p then return end
                                   local data = p.PlayerData
                               local meta = data.metadata or {}
    if meta.isdead or meta.inlaststand then return end
    local ped = GetPlayerPed(id)
                          if ped == 0 or GetEntityHealth(ped) <= 0 or GetVehiclePedIsIn(ped, false) ~= 0 then return end
    return data.citizenid, GetEntityCoords(ped)
end

function FEXCBS.clear(state, kill)
    if chairs[state.key] ~= state then return end
    chairs[state.key], seated[state.id] = nil, nil
    if GetPlayerName(state.id) then Player(state.id).state:set('FEXCBS', nil, true) end
    TriggerClientEvent('FEXCBS:exit', state.id, state.key, kill == true)
    if state.started then TriggerClientEvent('FEXCBS:stop', -1, state.id) end
end

function FEXCBS.valid(state)
    if GetPlayerRoutingBucket(state.id) ~= state.bucket then return false end
                local cid, pos = FEXCBS.character(state.id)
   
   
   
    return cid == state.cid and #(pos - state.point) <= (state.ready and 1.65 or 3.5)
end

lib.callback.register('FEXCBS:chair', function(src, index, action, selected)
    local now = GetGameTimer()
    if now < (cooldown[src] or 0) then return end
    cooldown[src] = now + 250
                      local c = type(index) == 'number' and FEX.COORDS[index]
    if not c or seated[src] then return end
    local cid, pos = FEXCBS.character(src)
             if not cid or #(pos - c.xyz) > 2.8 then return end
    local bucket = GetPlayerRoutingBucket(src)
    local key = ('%s:%s'):format(bucket,index)
    local state = chairs[key]
    if state and not FEXCBS.valid(state) then FEXCBS.clear(state) state = nil end
    if action == 'open' and state then
        return { occupied = true, busy = not state.ready or state.started ~= nil, token = state.token }
    end
    if action == 'kill' then
        if not state or selected ~= state.token or not state.ready or state.started then return end
        state.started = now
        for _,raw in ipairs(GetPlayers()) do
            local id = tonumber(raw)
            if GetPlayerRoutingBucket(id) == bucket and #(GetEntityCoords(GetPlayerPed(id)) - c.xyz) < 35.0 then
                          TriggerClientEvent('FEXCBS:shock', id, state.id, index)
            end
        end
        SetTimeout(5000, function()
                             if chairs[key] == state then FEXCBS.clear(state, FEXCBS.valid(state)) end
        end)
        return true
    end
    if state or (action ~= 'open' and action ~= 'seat') then return end
    local options = {}
    for _,raw in ipairs(GetPlayers()) do
        local id = tonumber(raw)
        if id ~= src and not seated[id] and GetPlayerRoutingBucket(id) == bucket then
            local char, p = FEXCBS.character(id)
            if char and #(p - c.xyz) <= 3.2 and #(p - pos) <= 3.2 then
                if action == 'seat' and selected == char then
                    state = { key = key, id = id, cid = char, point = c.xyz, index = index, bucket = bucket, token = now, operator = src }
                               chairs[key], seated[id] = state, state
                    TriggerClientEvent('FEXCBS:sit', id, index, key)
                    SetTimeout(9000, function()
                        if not state.ready then FEXCBS.clear(state) end
                    end)
                             return true
                end
                options[#options+1] = { label = char, value = char }
            end
        end
    end
    if action == 'open' then return { options = options } end
end)

RegisterNetEvent('FEXCBS:ready', function(key)
    local state = seated[source]
    if state and state.key == key and not state.ready then
        state.ready = true
        Player(state.id).state:set('FEXCBS', state.index, true)
    end
end)

AddEventHandler('playerDropped', function()
    local id = source
    cooldown[id] = nil
    if seated[id] then FEXCBS.clear(seated[id]) end

    for _,state in pairs(chairs) do
        if state.operator == id and not state.started then FEXCBS.clear(state) end
    end
end)

CreateThread(function()
    while true do
        Wait(1000)
                  for _,state in pairs(chairs) do
                   
            if not FEXCBS.valid(state) or (not state.started and GetGameTimer() - state.token > 120000) then
                FEXCBS.clear(state)

            end
        end
    end
end)

