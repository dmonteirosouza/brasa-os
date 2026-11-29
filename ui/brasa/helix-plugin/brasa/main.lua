-- SPDX-License-Identifier: GPL-3.0-or-later
-- Brasa OS 0.1: native HelixScreen XML/Lua UI. Kiln OS / HelixScreen retained.
-- No heat, motion, extrusion or fan command is issued during startup/rendering.
local S = {}
local function str(k,v) S[k]=helix.subject.string(k,v or "--"); return S[k] end
local function int(k,v) S[k]=helix.subject.int(k,v or 0); return S[k] end
for _,k in ipairs({"state_text","network","nozzle","nozzle_target","bed","bed_target","filename","progress_text","job_detail","job_action","loaded","ifs_state","selection","ifs_hint","fan_applied","fan_requested","fan_reason","adaptive_text","hotend_fan","pcb_fan"}) do str(k) end
for _,k in ipairs({"page","selected_slot","progress","printing","ifs_locked","job_disabled"}) do int(k) end
S.ifs_locked:set(1); S.job_disabled:set(1); S.selected_slot:set(2)
for i=1,4 do str("material"..i);str("slot_state"..i);int("color"..i,0x808080) end
for i=0,2 do int("nav_color"..i,0x304650) end
for i=1,4 do int("slot_border"..i,0x304650) end
int("state_color",0x70d5a1);int("network_color",0xa5bac4)
str("edit_material");str("edit_color");str("edit_temperature")
local status, surface, auto_opened = {}, nil, false
local function round(x) return math.floor((tonumber(x) or 0)+0.5) end
local function pct(x) return tostring(round((tonumber(x) or 0)*100)).."%" end
local function ready()
 return helix.printer.get("connected") == true and helix.printer.get("klippy_state") == "ready"
end
local function busy()
 local p=status.print_stats or {}; local i=status.ifs or {}
 return p.state=="printing" or p.state=="paused" or i.busy==true or (i.operation and i.operation~="")
end
local function material(i)
 local m=status.ifs_materials or {};return (m.slots or {})[tostring(i)] or {}
end
local function render()
 local ok=ready(); local p=status.print_stats or {};local i=status.ifs or {};local tf=status.thermal_fan or {}
 local printing=p.state=="printing" or p.state=="paused"
 local state=({printing="Imprimindo",paused="Pausada",complete="Pronta · impressão concluída",standby="Pronta",cancelled="Pronta · impressão cancelada",error="Erro de impressão"})[p.state] or "Pronta"
 S.state_text:set(ok and state or "Sem conexão com Klipper")
 S.state_color:set(not ok and 0xff9197 or p.state=="paused" and 0xecaa73 or p.state=="printing" and 0x8cb8fc or p.state=="error" and 0xff9197 or 0x70d5a1)
 S.printing:set(ok and printing and 1 or 0)
 S.ifs_locked:set((not ok or busy() or i.connected~=true) and 1 or 0)
 for _,q in ipairs({{"nozzle","extruder"},{"bed","heater_bed"}}) do
  local h=status[q[2]] or {}
  S[q[1]]:set(ok and h.temperature and string.format("%.1f°C",h.temperature) or "--°C")
  S[q[1].."_target"]:set(ok and h.target and (h.target>0 and ("/ "..round(h.target).."°C") or "Desligado") or "Sem dados")
 end
 local file=p.filename or ""; S.filename:set(file~="" and file:gsub(".*/","") or "Nenhum arquivo selecionado")
 local prog=round(((status.virtual_sdcard or {}).progress or 0)*100)
 S.progress:set(ok and prog or 0);S.progress_text:set(ok and (printing and (prog.."%") or p.state=="complete" and "Concluída" or "Pronta") or "--")
 local info=p.info or {}; local elapsed=round((p.print_duration or 0)/60)
 local layer=(info.current_layer and info.total_layer) and (" · camada "..info.current_layer.."/"..info.total_layer) or ""
 local remaining=""
 if printing and prog>0 and prog<100 then remaining=" · ~"..round(elapsed*(100-prog)/prog).." min restantes" end
 S.job_detail:set(ok and (elapsed.." min"..remaining..layer) or "Aguardando dados atuais da impressora")
 S.job_action:set(p.state=="printing" and "Pausar" or p.state=="paused" and "Continuar" or "Reimprimir última")
 S.job_disabled:set((not ok or (not printing and file=="")) and 1 or 0)
 S.loaded:set(ok and (i.channel and i.channel>0 and "No bico: slot "..i.channel or "Nenhum slot no bico") or "IFS sem dados atuais")
 local selected=S.selected_slot:get()
 for n=0,2 do S["nav_color"..n]:set(S.page:get()==n and 0x079e98 or 0x304650) end
 for n=1,4 do
  S["slot_border"..n]:set(selected==n and 0x079e98 or 0x304650)
  local m=material(n);S["material"..n]:set(ok and (m.type or "Não definido") or "--")
  local color=type(m.color)=="string" and m.color:match("^#(%x%x%x%x%x%x)$")
  S["color"..n]:set(ok and color and tonumber(color,16) or 0x808080)
  local present=false
  for _,c in ipairs(i.loaded_channels or {}) do if c==n then present=true end end
  S["slot_state"..n]:set(not ok and "Sem dados" or i.channel==n and "No bico" or present and "Disponível" or "Sem filamento")
 end
 S.ifs_state:set(not ok and "IFS sem conexão" or i.connected~=true and "IFS desconectado" or busy() and "IFS ocupado · aguarde" or "4 slots · "..S.loaded:get())
 local m=material(selected)
 S.edit_material:set(m.type or "Não definido");S.edit_color:set(m.color or "Não definida");S.edit_temperature:set(m.temp and round(m.temp).."°C" or "Automática")
 S.selection:set("Slot "..selected.." · "..(m.type or "Não definido")..(m.temp and " · "..round(m.temp).."°C" or ""))
 S.ifs_hint:set(S.ifs_locked:get()==1 and "Ações disponíveis com a impressora parada e o IFS conectado." or "Selecionar um slot não move o filamento. Confirme para carregar ou ejetar.")
 local part=status["fan_generic fanM106"] or {}
 S.fan_applied:set(ok and pct(tf.applied_speed or part.speed) or "--%")
 S.fan_requested:set(ok and ("Solicitado: "..pct(tf.requested_speed or part.speed)) or "Solicitado: --")
 local reasons={inactive="Aguardando impressão · controle disponível",disabled="Controle adaptativo desligado",normal="Acompanhando a ventilação solicitada",holding="Mantendo a temperatura do bico",recovering="Restaurando a ventilação gradualmente",temperature_low="Reduzindo a ventilação para recuperar a temperatura"}
 S.fan_reason:set(not ok and "Sem dados atuais. Controles indisponíveis." or tf.active and ((reasons[tf.reason] or "Controle térmico ativo").." · bico "..S.nozzle:get()) or (reasons[tf.reason] or "Pronta para controle adaptativo"))
 S.adaptive_text:set(tf.enabled==true and "Adaptativo: ligado" or tf.enabled==false and "Adaptativo: desligado" or "Adaptativo indisponível")
 S.hotend_fan:set(ok and pct((status["heater_fan heat_fan"] or {}).speed) or "--%")
 S.pcb_fan:set(ok and pct((status["fan_generic pcb_fan"] or {}).speed) or "--%")
end
local function refresh()
 local r,err=helix.moonraker.query({print_stats=true,ifs=true,ifs_materials=true,thermal_fan=true,extruder={"temperature","target"},heater_bed={"temperature","target"},virtual_sdcard={"progress"},["fan_generic fanM106"]={"speed"},["heater_fan heat_fan"]={"speed"},["fan_generic pcb_fan"]={"speed"}})
 if not r then return false,err end
 local value=r.result or r
 if type(value.status)~="table" then return false,"Resposta de status inválida" end
 status=value.status;render();return true
end
local function guard(idle)
 local ok,err=refresh()
 if not ok or not ready() then helix.ui.toast("Impressora indisponível: "..tostring(err or "Klipper não está pronto"),"warning");return false end
 if idle and (busy() or (status.ifs or {}).connected~=true) then helix.ui.toast("Aguarde a impressão/operação do IFS terminar.","warning");return false end
 return true
end
local function command(line)
 local ok,err=helix.gcode(line)
 if not ok then helix.ui.toast(tostring(err),"error") end
 helix.timer.after(500,refresh)
end
local function open()
 if not surface or not surface:is_open() then surface=helix.ui.overlay("brasa__screen") end
end
helix.ui.on("open",open)
helix.ui.on("close",function() if surface then surface:close() end end)
helix.ui.on("page",function(arg) local n=tonumber(arg);if n and n>=0 and n<=2 then S.page:set(n);render() end end)
helix.ui.on("select",function(arg) local n=tonumber(arg);if n and n>=1 and n<=4 then S.selected_slot:set(n);render() end end)
helix.ui.on("select_open",function(arg) local n=tonumber(arg);if n and n>=1 and n<=4 then S.selected_slot:set(n);S.page:set(1);render() end end)
helix.ui.on("about",function() helix.ui.confirm("Brasa OS · 0.1.0","Interface Brasa OS para AD5X 2.\nBase do sistema: Kiln OS (fork de djvalic/kiln-os).\nBase da interface: HelixScreen, Preston Brown / 356C LLC.\nCódigo GPL-3.0-or-later e respectivas licenças preservados.\nAcesso aos menus completos: Mais.",{confirm_text="Entendi"}) end)
local network_info="Consultando rede local…"
local function network()
 if not helix.printer.get("connected") then S.network_color:set(0xff9197);S.network:set("Sem conexão");network_info="Moonraker local desconectado.";return end
 local r=helix.moonraker.call("machine.system_info")
 local value=r and (r.result or r) or {}
 local net=(value.system_info or {}).network or {}
 local function address(v)
  for _,ip in ipairs((v or {}).ip_addresses or {}) do if ip.family=="ipv4" and not ip.is_link_local then return ip.address end end
 end
 local ip=address(net.wlan0);local ethernet=address(net.eth0)
 S.network_color:set((ip or ethernet) and 0x70d5a1 or 0xecaa73)
 S.network:set(ip and "Wi-Fi conectado" or ethernet and "Rede por cabo" or "Rede sem endereço")
 network_info=(ip and "Wi-Fi: "..ip or ethernet and "Ethernet: "..ethernet or "Sem endereço IPv4 informado").."\nMoonraker local: conectado\nKlipper: "..tostring(helix.printer.get("klippy_state") or "desconhecido").."\nConexão local não confirma acesso à Internet."
end
helix.ui.on("network",function() network();helix.ui.confirm("Conexão da AD5X 2",network_info,{confirm_text="Fechar"}) end)
helix.ui.on("job",function()
 if not guard(false) then return end
 local p=status.print_stats or {}
 if p.state=="printing" then command("PAUSE")
 elseif p.state=="paused" then command("RESUME")
 elseif p.filename and p.filename~="" then
  local filename=p.filename
  helix.ui.confirm("Reimprimir última peça?","Confirme que a mesa está limpa e livre.\n"..filename,{confirm_text="Reimprimir",on_confirm=function()
   if not guard(false) then return end
   local st=(status.print_stats or {}).state
   if st=="printing" or st=="paused" then helix.ui.toast("Já existe uma impressão em andamento.","warning");return end
   local ok,err=helix.moonraker.call("printer.print.start",{filename=filename});if not ok then helix.ui.toast(tostring(err),"error") end
  end})
 end
end)
helix.ui.on("cancel",function()
 helix.ui.confirm("Cancelar impressão?","O trabalho em andamento será interrompido.",{severity="warning",confirm_text="Cancelar impressão",on_confirm=function() if guard(false) then command("CANCEL_PRINT") end end})
end)
for _,action in ipairs({"load","eject"}) do
 helix.ui.on(action,function()
  if not guard(true) then return end
  local slot=S.selected_slot:get()
  local label=action=="load" and "Carregar" or "Ejetar"
  helix.ui.confirm(label.." slot "..slot.."?","A operação pode aquecer o bico e movimentar a impressora. Mantenha a área livre.",{confirm_text=label,on_confirm=function()
   if guard(true) then command((action=="load" and "IFS_LOAD" or "IFS_EJECT").." SLOT="..slot.." HOME=1") end
  end})
 end)
end
helix.ui.on("edit",function()
 if guard(true) then helix.ui.overlay("brasa__edit") end
end)
helix.ui.on("edit_material",function()
 if not guard(true) then return end
 local slot=S.selected_slot:get();local m=material(slot)
 helix.ui.edit_text({title="Material do slot "..slot,value=m.type or "PLA",max_length=16,on_accept=function(text)
  if not text:match("^[%w%-]+$") then helix.ui.toast("Informe um material como PLA, PETG ou TPU.","warning");return end
  if guard(true) then command("IFS_SET_MATERIAL SLOT="..slot.." TYPE="..text:upper()) end
 end})
end)
helix.ui.on("edit_color",function()
 if not guard(true) then return end
 local slot=S.selected_slot:get();local m=material(slot)
 helix.ui.edit_text({title="Cor do slot "..slot.." (ex.: FF0000 = vermelho)",value=(m.color or "#FFFFFF"):gsub("#",""),max_length=7,on_accept=function(text)
  local color=text:match("^#?(%x%x%x%x%x%x)$")
  if not color then helix.ui.toast("Informe os seis dígitos da cor, como FFFFFF.","warning");return end
  if guard(true) then command("IFS_SET_MATERIAL SLOT="..slot.." COLOR="..color) end
 end})
end)
helix.ui.on("edit_temperature",function()
 if not guard(true) then return end
 local slot=S.selected_slot:get();local m=material(slot)
 helix.ui.edit_number({title="Temperatura de carga do slot "..slot,value=round(m.temp or 220),min=150,max=350,unit="°C",on_accept=function(n)
  if guard(true) then command("IFS_SET_MATERIAL SLOT="..slot.." TEMP="..round(n)) end
 end})
end)
helix.ui.on("temperature",function(arg)
 if not guard(false) then return end
 local heater=arg=="bed" and "heater_bed" or "extruder";local max=heater=="extruder" and 300 or 110
 helix.ui.edit_number({title=heater=="extruder" and "Temperatura do bico" or "Temperatura da mesa",value=(status[heater] or {}).target or 0,min=0,max=max,unit="°C",on_accept=function(n)
  if guard(false) then command("SET_HEATER_TEMPERATURE HEATER="..heater.." TARGET="..round(n)) end
 end})
end)
local function set_fan(n)
 if guard(false) then command("SET_FAN_SPEED FAN=fanM106 SPEED="..string.format("%.3f",math.max(0,math.min(100,n))/100)) end
end
helix.ui.on("fan_delta",function(arg)
 if not guard(false) then return end
 local t=status.thermal_fan or {};local part=status["fan_generic fanM106"] or {}
 set_fan(round((t.requested_speed or part.speed or 0)*100)+(tonumber(arg) or 0))
end)
helix.ui.on("fan_set",function()
 if not guard(false) then return end
 local t=status.thermal_fan or {};local part=status["fan_generic fanM106"] or {}
 helix.ui.edit_number({title="Ventilação solicitada para a peça",value=round((t.requested_speed or part.speed or 0)*100),min=0,max=100,unit="%",on_accept=set_fan})
end)
helix.ui.on("adaptive",function()
 if not guard(false) then return end
 local t=status.thermal_fan or {}
 if t.enabled==nil then helix.ui.toast("Plugin thermal-fan indisponível.","warning");return end
 local enabled=t.enabled
 helix.ui.confirm(enabled and "Desligar controle adaptativo?" or "Ligar controle adaptativo?","Apenas a ventoinha da peça é ajustada. Hotend e placa permanecem automáticos.",{confirm_text="Confirmar",on_confirm=function() if guard(false) then command("THERMAL_FAN ENABLE="..(enabled and "0" or "1")) end end})
end)
helix.moonraker.subscribe({print_stats=true,ifs=true,ifs_materials=true,thermal_fan=true,extruder={"temperature","target"},heater_bed={"temperature","target"},virtual_sdcard={"progress"},["fan_generic fanM106"]={"speed"},["heater_fan heat_fan"]={"speed"},["fan_generic pcb_fan"]={"speed"}},function(delta,snapshot)
 if snapshot then status={} end
 for object,fields in pairs(delta) do
  status[object]=status[object] or {};for k,val in pairs(fields) do status[object][k]=val end
 end
 render()
end)
helix.printer.watch("connected",function() render() end)
helix.printer.watch("klippy_state",function() render() end)
helix.timer.every(10000,network)
helix.timer.after(1000,function() network();refresh() end)
helix.timer.after(4000,function() if not auto_opened then auto_opened=true;open() end end)
render()
