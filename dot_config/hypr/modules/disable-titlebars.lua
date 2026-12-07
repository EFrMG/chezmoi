-- Disable decorative title bars on floating windows.
if hl.plugin and hl.plugin.hyprbars then
  hl.config({ plugin = { hyprbars = { enabled = false } } })
end
