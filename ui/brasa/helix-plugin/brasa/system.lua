-- SPDX-License-Identifier: GPL-3.0-or-later
return function(T, guard, read_status, busy, confirm)
 local show, loading, requesting
 local actions = {
  restart = {service='helixscreen',method='machine.services.restart',title='system_restart',prompt='system_restart_prompt'},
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

 local function safe()
  if not guard(false) then return false end
  local s=read_status()
  local p,setup=s.print_stats or {},s.ad5x_setup or {}
  if not p.state or busy() or setup.state=='running' or setup.state=='waiting_user'
      or (s.extruder or {}).target~=0 or (s.heater_bed or {}).target~=0 then
   helix.ui.toast(T('system_busy'),'warning')
   return false
  end
  return true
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

  available.restart=contains(info.available_services,actions.restart.service)
  available.recovery=contains(os.features,actions.recovery.feature)
  show=helix.ui.overlay('brasa__system',{
   title=T('system_title'),firmware_label=T('system_firmware'),firmware=os.os_version or T('no_data'),
   kernel_label=T('system_kernel'),kernel=os.kernel or T('no_data'),
   diagnosis=T('alerts_diagnostics'),diagnosis_detail=T('system_diagnosis_detail'),
   restart=T('system_restart'),restart_detail=T(available.restart and 'system_restart_detail' or 'system_unavailable'),
   recovery=T('system_recovery'),recovery_detail=T(available.recovery and 'system_recovery_detail' or 'system_unavailable'),
   native=T('more_native'),native_detail=T('system_native_detail'),
   on_close=function()show=nil end,
  })
 end)

 helix.ui.on('system_action',function(name)
  local action=actions[name]
  if not show or not action or requesting then return end
  if not available[name] then
   helix.ui.toast(T('system_unavailable'),'info')
   return
  end
  local current=show
  if not safe() or show~=current or requesting then return end
  confirm(T(action.title),T(action.prompt),{
   severity='warning',confirm_text=T(action.title),
   on_confirm=function()
    if show~=current or requesting then return end
    requesting=true
    if not safe() or show~=current then requesting=false;return end
    local reply=helix.moonraker.call(action.method,action.service and {service=action.service} or {})
    requesting=false
    if reply then helix.ui.toast(T('system_requested'),'info')
    else helix.ui.toast(T('system_failed'),'warning') end
   end,
  })
 end)

 return function()
  if show then show:close() end
 end
end
