-- SPDX-License-Identifier: GPL-3.0-or-later
return function(T, guard, read_status, busy, confirm, refresh)
 local show, services, loading, requesting, emergency
 local restart
 local actions = {
  restart = {service='helixscreen',method='machine.services.restart',title='system_restart',prompt='system_restart_prompt'},
  klipper = {service='klipper',method='machine.services.restart',title='system_klipper',prompt='system_klipper_prompt',progress='system_klipper_wait'},
  moonraker = {service='moonraker',method='machine.services.restart',title='system_moonraker',prompt='system_moonraker_prompt',progress='system_moonraker_wait'},
  firmware = {method='printer.firmware_restart',title='system_firmware_restart',prompt='system_firmware_prompt',progress='system_klipper_wait'},
  recovery = {feature='boot_recovery',method='machine.kiln_os.boot_recovery',title='system_recovery',prompt='system_recovery_prompt'},
 }
 local available = {}

 local function result(reply)
  return type(reply)=='table' and (reply.result or reply) or {}
 end

 local function contains(values, target)
  for _,value in ipairs(values or {}) do
   if value==target then return true end
  end
  return false
 end

 local function safe(action)
  if action==actions.firmware and helix.printer.get('connected') then
   local info=result(helix.moonraker.call('server.info'))
   -- A stopped firmware cannot answer the live printer-object query.
   -- Use the recovery RPC only after Moonraker confirms the terminal fault.
   if info.klippy_state=='shutdown' or info.klippy_state=='error' then return true end
  end
  if not guard(false) then return false end
  local s=read_status()
  local p,setup=s.print_stats or {},s.ad5x_setup or {}
  if not p.state or busy() or (s.virtual_sdcard or {}).is_active
      or setup.state=='running' or setup.state=='waiting_user'
      or (action==actions.klipper or action==actions.firmware) and setup.pending_save
      or (s.extruder or {}).target~=0 or (s.heater_bed or {}).target~=0 then
   helix.ui.toast(T('system_busy'),'warning')
   return false
  end
  return true
 end

 local function connected()
  return helix.printer.get('connected')==true
 end

 local function clear_restart()
  local pending=restart
  restart=nil
  if pending and pending.timer then pending.timer:cancel() end
 end

 local function start_restart(action)
  if not action.progress then return end
  local pending={progress=action.progress,initial=helix.printer.get('klippy_state'),connected=connected()}
  restart=pending
  pending.timer=helix.timer.after(45000,function()
   if restart~=pending then return end
   clear_restart()
   refresh()
   helix.ui.toast(T('system_restart_timeout'),'warning')
  end)
  refresh()
  return pending
 end

 local function connection_label()
  if not restart then return end
  local state=helix.printer.get('klippy_state')
  local online=connected()
  local ready=online and state=='ready'
  -- A successful RPC acknowledges the request. Wait for the connection to
  -- actually go away and come back before announcing that the printer is ready.
  if not ready then
   if state~=restart.initial or online~=restart.connected then restart.interrupted=true end
   if state=='startup' then restart.startup=true end
   if restart.startup and (state=='shutdown' or state=='error') then clear_restart();return end
  elseif restart.interrupted or restart.initial~='ready' then
   clear_restart()
   helix.ui.toast(T('system_restart_ready'),'success')
   return
  end
  return restart.progress
 end

 helix.ui.on('system',function()
  if show or loading then return end
  loading=true
  local os, info = {}, {}
  if helix.printer.get('connected') then
   os=result(helix.moonraker.call('machine.kiln_os.info'))
   info=result(helix.moonraker.call('machine.system_info')).system_info or {}
  end
  loading=false

  for key,action in pairs(actions) do
   if action.service then available[key]=contains(info.available_services,action.service) end
  end
  available.firmware=connected()
  available.recovery=contains(os.features,actions.recovery.feature)
  show=helix.ui.overlay('brasa__system',{
   title=T('system_title'),firmware_label=T('system_firmware'),firmware=os.os_version or T('no_data'),
   kernel_label=T('system_kernel'),kernel=os.kernel or T('no_data'),
   diagnosis=T('alerts_diagnostics'),diagnosis_detail=T('system_diagnosis_detail'),
   restart=T('system_services'),restart_detail=T('system_services_detail'),
   recovery=T('system_recovery'),recovery_detail=T(available.recovery and 'system_recovery_detail' or 'system_unavailable'),
   native=T('more_native'),native_detail=T('system_native_detail'),
   on_close=function()show=nil end,
  })
 end)

 helix.ui.on('system_services',function()
  if not show or services then return end
  local attrs={title=T('system_services'),status=T('printer_status'),on_close=function()services=nil end}
  for _,name in ipairs({'restart','klipper','moonraker','firmware'}) do
   attrs[name]=T(actions[name].title)
   local detail=name=='firmware' and 'system_firmware_detail' or actions[name].title..'_detail'
   attrs[name..'_detail']=T(available[name] and detail or 'system_unavailable')
  end
  services=helix.ui.overlay('brasa__services',attrs)
 end)

 helix.ui.on('system_action',function(name)
  local action=actions[name]
  local owner=name=='recovery' and show or services
  if not owner or not action or requesting or restart or emergency then return end
  if not available[name] then
   helix.ui.toast(T('system_unavailable'),'info')
   return
  end
  local function current()return owner==(name=='recovery' and show or services) end
  if not safe(action) or not current() or requesting or restart or emergency then return end
  confirm(T(action.title),T(action.prompt),{
   severity='warning',confirm_text=T(action.title),
   on_confirm=function()
    if not current() or requesting or restart or emergency then return end
    requesting=true
    if not safe(action) or not current() or emergency then requesting=false;return end
    local pending=start_restart(action)
    local reply=helix.moonraker.call(action.method,action.service and {service=action.service} or {})
    requesting=false
    if not reply and (not pending or pending==restart and not pending.interrupted) then
     clear_restart()
     refresh()
     helix.ui.toast(T('system_failed'),'warning')
    elseif not action.progress then
     helix.ui.toast(T('system_requested'),'info')
    end
   end,
  })
 end)

 helix.ui.on('system_emergency',function()
  if emergency then return end
  if not connected() then helix.ui.toast(T('system_stop_offline'),'error');return end
  confirm(T('system_stop'),T('system_stop_prompt'),{
   severity='warning',confirm_text=T('system_stop_confirm'),
   on_confirm=function()
    if emergency then return end
    if not connected() then helix.ui.toast(T('system_stop_offline'),'error');return end
    -- The emergency RPC bypasses the normal G-code queue and all idle checks.
    emergency=true
    clear_restart()
    refresh()
    local reply=helix.moonraker.call('printer.emergency_stop')
    emergency=false
    if reply then helix.ui.toast(T('system_stop_sent'),'warning')
    else helix.ui.toast(T('system_stop_failed'),'error') end
   end,
  })
 end)

 return {
  connection_label=connection_label,
  close=function()
   if services then services:close() end
   if show then show:close() end
  end,
 }
end
