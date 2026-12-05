local races, membership, pending = {}, {}, {}
local serial = 0
local blocked = {}
for _,m in ipairs(Config.BlockedModels) do blocked[joaat(m)] = true end
local allowed = {automobile=true,bike=true,quadbike=true}
local function vehicle(s)
 local p=GetPlayerPed(s); if p==0 then return end
 local v=GetVehiclePedIsIn(p,false)
 if v==0 or GetPedInVehicleSeat(v,-1)~=p or not allowed[GetVehicleType(v)] or blocked[GetEntityModel(v)] then return end
 return v,GetEntityCoords(p)
end
local function msg(s,t) TriggerClientEvent('hexr:notice',s,t) end
local function close(r,reason)
 for s in pairs(r.members) do membership[s]=nil; TriggerClientEvent('hexr:end',s,reason) end
 races[r.id]=nil
end
local function remove(s,reason)
 local r=races[membership[s]]; if not r then return end
 r.members[s]=nil; r.names[s]=nil; membership[s]=nil
 local empty=not next(r.members)
 if empty and r.state~='lobby' then
  reason=reason..' Race ended: no eligible racers remain. No reward awarded.'
  print(('[Hex-Racing] Race %s cancelled: no eligible racers remain.'):format(r.id))
 end
 TriggerClientEvent('hexr:end',s,reason)
 if r.host==s and r.state=='lobby' then close(r,'Host left the lobby.')
 elseif empty then close(r,'Race ended: no eligible racers remain.') end
end
local function count(r) local n=0; for _ in pairs(r.members) do n=n+1 end; return n end
local function racerName(s, name, r)
 if type(name)~='string' then msg(s,'Enter a racer name.'); return end
 name=name:match('^%s*(.-)%s*$')
 local length=utf8.len(name)
 if not length or length<2 or length>32 or name:find('[%c<>~%^]') then msg(s,'Enter a valid racer name (2-32 characters).'); return end
 if r then for _,existing in pairs(r.names) do if existing:lower()==name:lower() then msg(s,'That racer name is already taken.'); return end end end
 return name
end
local function snapshot(s)
 local p=GetPlayerPed(s); if p==0 then return end
 local pos=GetEntityCoords(p); local list={}
 for id,r in pairs(races) do
 if r.state=='lobby' and r.bucket==GetPlayerRoutingBucket(s) and #(pos-r.origin)<=Config.JoinRadius then
 list[#list+1]={id=id,host=r.names[r.host],count=count(r)} end end
 local r=races[membership[s]]; local mine=nil
 if r then local names={}; for id,name in pairs(r.names) do names[#names+1]={name=name,host=id==r.host} end; mine={id=r.id,host=r.host==s,count=count(r),state=r.state,names=names} end
 TriggerClientEvent('hexr:state',s,{lobbies=list,mine=mine,max=Config.MaxPlayers})
end
RegisterNetEvent('hexr:list',function() snapshot(source) end)
RegisterNetEvent('hexr:create',function(_,name)
 local s=source; if membership[s] then return end
 local v,pos=vehicle(s); if not v then return msg(s,'You must drive an eligible ground vehicle.') end
 name=racerName(s,name); if not name then return end
 serial=serial+1; races[serial]={id=serial,host=s,origin=pos,bucket=GetPlayerRoutingBucket(s),members={[s]=v},names={[s]=name},state='lobby',created=os.time()}; membership[s]=serial; snapshot(s)
end)
RegisterNetEvent('hexr:join',function(id,name)
 local s=source; local r=races[tonumber(id)]; if membership[s] or not r or r.state~='lobby' or count(r)>=Config.MaxPlayers then return end
 local v,pos=vehicle(s); if not v or #(pos-r.origin)>Config.JoinRadius or GetPlayerRoutingBucket(s)~=r.bucket then return msg(s,'Drive an eligible vehicle within the lobby radius.') end
 name=racerName(s,name,r); if not name then return end
 r.members[s]=v; r.names[s]=name; membership[s]=r.id; snapshot(s)
end)
RegisterNetEvent('hexr:leave',function() local s=source; local r=races[membership[s]]; if r and r.state=='lobby' then remove(s,'Left lobby.'); snapshot(s) end end)
RegisterNetEvent('hexr:start',function()
 local s=source; local r=races[membership[s]]; if not r or r.host~=s or r.state~='lobby' then return end
 if count(r)<Config.MinPlayers then return msg(s,'Not enough racers.') end
 for p,v in pairs(r.members) do local current,pos=vehicle(p); if current~=v or #(pos-r.origin)>Config.JoinRadius or GetPlayerRoutingBucket(p)~=r.bucket then return msg(s,'All racers must remain in their vehicles near the start.') end end
 local choices={}; for _,d in ipairs(Config.Destinations) do local dest=vector3(d.x,d.y,d.z); if #(vector2(dest.x,dest.y)-vector2(r.origin.x,r.origin.y))>=Config.MinDistance+Config.JoinRadius then choices[#choices+1]=dest end end
 if #choices==0 then return msg(s,'No eligible destination from here.') end
 r.dest=choices[math.random(#choices)]; r.state='countdown'; r.go=os.time()+Config.Countdown; r.expires=r.go+Config.RaceTimeout
 for p in pairs(r.members) do TriggerClientEvent('hexr:begin',p,{x=r.dest.x,y=r.dest.y,z=r.dest.z},Config.Countdown) end
end)
AddEventHandler('playerDropped',function() remove(source,'Disconnected'); pending[source]=nil end)
CreateThread(function()
 while true do
 Wait(next(races) and 200 or 1000)
 local now=os.time()
 for _,r in pairs(races) do
 if r.state=='lobby' then
 if now-r.created>Config.LobbyTimeout then close(r,'Lobby expired.') end
 else
 if now>=r.expires then close(r,'Race timed out.') else
 local winner=nil; local best=math.huge; local invalid={}
 for s,v in pairs(r.members) do
 local current,pos=vehicle(s)
 if current~=v or GetPlayerRoutingBucket(s)~=r.bucket then invalid[#invalid+1]=s
 elseif now>=r.go then local dist=#(pos-r.dest); if dist<=Config.FinishRadius and dist<best then winner=s; best=dist end end
 end
 local allInvalid = #invalid == count(r)
 for _,s in ipairs(invalid) do
  local reason='Disqualified: you exited or changed your vehicle, or no longer meet race requirements.'
  if allInvalid and count(r)>1 then reason=reason..' Race ended: no eligible racers remain. No reward awarded.' end
  remove(s,reason)
 end
 if winner and races[r.id] then
 local name=r.names[winner] or 'A racer'; close(r,name..' won the race!')
 local ok,reason=exports.ox_inventory:AddItem(winner,Config.RewardItem,Config.RewardAmount)
 if ok then msg(winner,('Reward: %s x%s'):format(Config.RewardItem,Config.RewardAmount)) else msg(winner,'Reward could not be delivered. Contact staff.'); print(('[Hex-Racing] Reward failed for %s (%s): %s'):format(name,winner,tostring(reason))) end
 end
 end end end end
end)
