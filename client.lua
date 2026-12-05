local opened,active,blip,frozen=false,false,nil,nil
local destination=nil
local function hide() opened=false; SetNuiFocus(false,false); SetNuiFocusKeepInput(false); SendNUIMessage({type='hide'}) end
local function notice(t) TriggerEvent('chat:addMessage',{args={'Hex-Racing',t}}) end
local function cleanup() active=false; destination=nil; if blip then RemoveBlip(blip); blip=nil end; if frozen and DoesEntityExist(frozen) then FreezeEntityPosition(frozen,false) end; frozen=nil; hide() end
RegisterCommand('hexracing',function() if active then return notice('Race already underway.') end; if opened then return hide() end; opened=true; SetNuiFocus(true,true); SetNuiFocusKeepInput(false); SendNUIMessage({type='show'}); TriggerServerEvent('hexr:list') end,false)
RegisterNUICallback('close',function(_,cb) hide(); cb({}) end)
for _,action in ipairs({'create','join','leave','start','list'}) do RegisterNUICallback(action,function(data,cb) TriggerServerEvent('hexr:'..action,data.id,data.name); cb({}) end) end
RegisterNetEvent('hexr:state',function(data) if opened then SendNUIMessage({type='state',data=data}) end end)
RegisterNetEvent('hexr:notice',function(t) notice(t); if opened then SendNUIMessage({type='notice',text=t}) end end)
RegisterNetEvent('hexr:end',function(t) cleanup(); notice(t) end)
RegisterNetEvent('hexr:begin',function(d,seconds)
 cleanup(); active=true; destination=vector3(d.x,d.y,d.z); blip=AddBlipForCoord(d.x,d.y,d.z); SetBlipSprite(blip,38); SetBlipRoute(blip,true); SetBlipRouteColour(blip,27); SetNewWaypoint(d.x,d.y)
 local v=GetVehiclePedIsIn(PlayerPedId(),false); if v~=0 then frozen=v; FreezeEntityPosition(v,true) end
 CreateThread(function() local finish=GetGameTimer()+seconds*1000; while active and GetGameTimer()<finish do Wait(0); BeginTextCommandPrint('STRING'); AddTextComponentSubstringPlayerName(('Race starts in %d'):format(math.ceil((finish-GetGameTimer())/1000))); EndTextCommandPrint(100,true) end; if frozen then FreezeEntityPosition(frozen,false); frozen=nil end; if active then notice('GO!') end end)
end)
CreateThread(function() while true do if active then Wait(0); if destination and #(GetEntityCoords(PlayerPedId())-destination)<200.0 then DrawMarker(1,destination.x,destination.y,destination.z-2.0,0.0,0.0,0.0,0.0,0.0,0.0,Config.FinishRadius*2,Config.FinishRadius*2,5.0,160,60,255,100,false,false,2,false,nil,nil,false) end else Wait(250) end end end)
AddEventHandler('onResourceStop',function(name) if name==GetCurrentResourceName() then cleanup() end end)
