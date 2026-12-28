-- SPDX-License-Identifier: GPL-3.0-or-later
local M={}

function M.ifs_load_slot(raw)
 if type(raw)~='string' then return end
 return tonumber(raw:lower():match('load channel ([1-4]): filament did not reach the toolhead'))
end

local reasons={
 {'automatic refill in progress','refill_guide_wait'},
 {'filament is still in the path','refill_guide_tail'},
 {'refill failed','refill_guide_failed'},
 {'selected reserve is unavailable','reserve_unavailable'},
 {'timer too close','alert_mcu_guide'},
 {'must home axis first','message_home_required'},
 {'move out of range','alert_motion_guide'},
 {'extrude below minimum temp','message_nozzle_cold'},
 {'not connected','disconnected'},
 {'file not found','file_directory_error'},
 {'ifs:', 'alert_ifs_guide'},
}

function M.describe(T,raw,fallback)
 local slot=M.ifs_load_slot(raw)
 if slot then return T('message_ifs_load_slot',slot) end
 if type(raw)=='string' then
  raw=raw:lower()
  for _,reason in ipairs(reasons) do
   if raw:find(reason[1],1,true) then return T(reason[2]) end
  end
 end
 return T(fallback or 'message_command_failed')
end

return M
