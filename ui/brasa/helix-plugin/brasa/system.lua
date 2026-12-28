-- SPDX-License-Identifier: GPL-3.0-or-later
local submenus=require('submenus')
return function(T, guard, read_status, busy, confirm)
 local update_name,update_repo='Brasa OS','https://github.com/dmonteirosouza/brasa-os'
 local show, loading, requesting, checking_updates, firmware
 local actions = {
  restart = {service='helixscreen',method='machine.services.restart',title='system_restart',prompt='system_restart_prompt'},
  klipper = {service='klipper',method='machine.services.restart',title='system_restart_klipper',prompt='system_klipper_prompt'},
  moonraker = {service='moonraker',method='machine.services.restart',title='system_restart_moonraker',prompt='system_moonraker_prompt'},
  recovery = {feature='boot_recovery',method='machine.kiln_os.boot_recovery',title='system_recovery',prompt='system_recovery_prompt'},
 }
 local available = {}
 local active_update={downloading=true,staging=true,rebooting=true}
 local update_errors={
  printing='system_busy',printer_busy='system_busy',resume_pending='system_updates_resume',
  print_state_unknown='system_updates_unknown',update_changed='system_updates_changed',
  update_busy='system_updates_busy',starting_up='system_updates_starting',
  download_failed='system_updates_download_failed',
 }

 local function result(reply)
  local value=type(reply)=='table' and (reply.result or reply)
  return type(value)=='table' and value or {}
 end

 local function contains(values, target)
  for _,value in ipairs(values or {}) do
   if value==target then return true end
  end
  return false
 end

 local function safe(installing)
  if not guard(false,installing) then return false end
  local s=read_status()
  local p,setup=s.print_stats or {},s.ad5x_setup or {}
  if not p.state or busy() or (s.virtual_sdcard or {}).is_active
      or setup.state=='running' or setup.state=='waiting_user'
      or (s.extruder or {}).target~=0 or (s.heater_bed or {}).target~=0 then
   helix.ui.toast(T('system_busy'),'warning')
   return false
  end
  local recovery=s.ad5x_resume or {}
  if installing and (recovery.interrupted or recovery.preparing or recovery.recovery) then
   helix.ui.toast(T('system_updates_resume'),'warning')
   return false
  end
  return true
 end

 local function install_error(reason)
  return T(update_errors[reason] or 'system_updates_install_failed')
 end

 local function read_update(reply)
  return (reply.version_info or {})[update_name] or {}
 end

 local function watch_install(version)
  if not helix.printer.get('connected') then return end
  local update=read_update(result(helix.moonraker.call('machine.update.status')))
  local progress=update.panel_update or {}
  if progress.version~=version then return end
  if progress.state=='failed' then
   helix.ui.toast(install_error(progress.reason),'warning')
  elseif progress.state=='rebooting' then
   helix.ui.toast(T('system_updates_rebooting'),'info')
  elseif active_update[progress.state] then
   helix.timer.after(1800,function()watch_install(version)end)
  end
 end

 local function confirm_install(owner,version,channel)
  if show~=owner or requesting then return end
  confirm(T('system_updates_install'),T('system_updates_install_prompt',version),{
   severity='warning',confirm_text=T('system_updates_install'),
   on_confirm=function()
    if show~=owner or requesting then return end
    requesting=true
    if not safe(true) or show~=owner then requesting=false;return end
    local reply,err=helix.moonraker.call('machine.kiln_os.install_update',{
     version=version,channel=channel,
    })
    requesting=false
    if result(reply).state=='downloading' then
     helix.ui.toast(T('system_updates_downloading',version),'info')
     helix.timer.after(1800,function()watch_install(version)end)
    else
     local reason=type(err)=='string' and err:match('%[([a-z_]+)%]')
     helix.ui.toast(install_error(reason),'warning')
    end
   end,
  })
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
  available.klipper=contains(info.available_services,actions.klipper.service)
  available.moonraker=contains(info.available_services,actions.moonraker.service)
  available.recovery=contains(os.features,actions.recovery.feature)
  firmware=os.os_version or T('no_data')
  show=submenus.show('brasa__system',{
   title=T('system_title'),updates=T('system_updates'),firmware=T('system_updates_installed',firmware),
   kernel_label=T('system_kernel'),kernel=os.kernel or T('no_data'),
   diagnosis=T('alerts_diagnostics'),diagnosis_detail=T('system_diagnosis_detail'),
   restart=T('system_restart'),restart_detail=T(available.restart and 'system_restart_detail' or 'system_unavailable'),
   klipper=T('system_restart_klipper'),klipper_detail=T(available.klipper and 'system_klipper_detail' or 'system_unavailable'),
   moonraker=T('system_restart_moonraker'),moonraker_detail=T(available.moonraker and 'system_moonraker_detail' or 'system_unavailable'),
   recovery=T('system_recovery'),recovery_detail=T(available.recovery and 'system_recovery_detail' or 'system_unavailable'),
   maintenance=T('service_title'),maintenance_detail=T('service_system_detail'),
   on_close=function()show=nil end,
  })
 end)

 local function show_updates(owner,refresh)
  if not owner or show~=owner or checking_updates then return end
  local online=helix.printer.get('connected')==true
  local reply={}
  if online then
   checking_updates=true
   if refresh then
    helix.ui.toast(T('system_updates_checking'),'info')
    reply=result(helix.moonraker.call('machine.update.refresh',{name=update_name}))
   else
    reply=result(helix.moonraker.call('machine.update.status'))
   end
   checking_updates=false
  end
  if show~=owner then return end
  local update=read_update(reply)
  local valid=update.is_valid and update.remote_url==update_repo
  local current=valid and update.version or firmware
  local progress=valid and update.panel_update or {}
  local updating=active_update[progress.state]
  local blocked=online and (busy() or reply.busy==true or updating)
  local available_version
  local details=T('system_updates_unavailable')
  if valid and not next(update.warnings or {}) then
   local published=update.remote_version
   if type(published)~='string' or published=='' or published=='?' then
    details=T('system_updates_empty')
   elseif update.update_available==true then
    details=T('system_updates_available',published)
    if progress.state and (update.channel=='stable' or update.channel=='test') then
     available_version=published
    end
   elseif update.update_available==false or published==current then
    details=T('system_updates_current')
   else
    details=T('system_updates_published',published)
   end
  end
  if updating then
   details=T('system_updates_'..progress.state,progress.version or T('no_data'))
  elseif blocked then
   details=details..'\n\n'..T('system_updates_busy')
  elseif progress.state=='failed' then
   details=details..'\n\n'..install_error(progress.reason)
  end
  local options={confirm_text=T('close')}
  if online and valid and not blocked then
   local function check_now()
    if show~=owner then return end
    if busy() then helix.ui.toast(T('system_updates_busy'),'info');return end
    show_updates(owner,true)
   end
   if available_version then
    local channel=update.channel
    options.confirm_text=T('system_updates_review')
    options.cancel_text=T('close')
    options.on_confirm=function()confirm_install(owner,available_version,channel)end
    options.alternate_text=T('system_updates_check')
    options.on_alternate=check_now
   elseif not refresh then
    options.confirm_text=T('system_updates_check')
    options.cancel_text=T('close')
    options.on_confirm=check_now
   end
  end
  confirm(T('system_updates'),T('system_updates_installed',current)..'\n\n'..details,options)
 end

 helix.ui.on('system_updates',function()show_updates(show,false)end)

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
