-- /www/cmd.lua: issue the operator command D T
local rc, why = os.cmd("D T")
print(rc, why)
