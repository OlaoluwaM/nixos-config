{ config, lib, ... }:
let
  # We use this `lua` function to mark text as Lua code. This way, we tell Home Manager to write that code directly into hyprland.lua without wrapping it in quotes.
  lua = lib.generators.mkLuaInline;
in
{
  config = lib.mkIf config.local.hyprland.enable {
    wayland.windowManager.hyprland.settings = {
      # GNOME lets a swipe continue past the last workspace into a fresh
      # empty one; with the wsCompact collapser below, that swipe-created
      # workspace IS the dynamic model's trailing empty slot.
      config.gestures.workspace_swipe_create_new = true;

      /*
                  Keep occupied workspaces numbered from 1 without gaps. For example,
                  if you close the last window on workspace 2, it stays empty while
                  you’re there. Once you leave, workspace 3 becomes workspace 2.
                  Its windows keep their layout because only the workspace number changes.

                  If workspaces 1 and 2 are occupied and you jump to an empty workspace 5,
                  the next renumbering pass makes it workspace 3, the next free number.

                  Skip special workspaces such as scratchpads. If regular workspaces
                  span multiple monitors, leave their numbers alone.

                  This is to emulate GNOME-style dynamic workspaces.

                  We need this function because Hyprland doesn't support the dynamic behavior we designed above by default. Hyprland just removes empty workspaces when you leave them. This function closes the gaps in their numbers. For example, when workspace 2 disappears, workspace 3 becomes workspace 2 and keeps its windows and layout.
      */
      wsCompact = {
        _var = lua ''
          (function()
            local pending = false
            local function compact()
              pending = false
              local monitors = {}
              local normal = {}
              for _, ws in ipairs(hl.get_workspaces()) do
                if ws.id and ws.id > 0 and not ws.special then
                  table.insert(normal, ws)
                  monitors[ws.monitor and ws.monitor.name or "?"] = true
                end
              end
              local monitorCount = 0
              for _ in pairs(monitors) do monitorCount = monitorCount + 1 end
              if monitorCount > 1 then return end
              table.sort(normal, function(a, b) return a.id < b.id end)
              local taken = {}
              local viewedEmpty = nil
              for _, ws in ipairs(normal) do
                taken[ws.id] = true
                if ws.active and ws.windows == 0 then viewedEmpty = ws.id end
              end
              local function renumber(from, to)
                hl.dispatch(hl.dsp.workspace.change_id({ workspace = from, id = to }))
                taken[from] = nil
                taken[to] = true
              end
              local expected = 1
              for _, ws in ipairs(normal) do
                if ws.windows > 0 then
                  if ws.id ~= expected then
                    -- the viewed empty workspace holds this number: leave
                    -- everything above it alone until it is left
                    if taken[expected] then return end
                    renumber(ws.id, expected)
                  end
                  expected = expected + 1
                end
              end
              -- the viewed empty workspace past the trailing slot
              -- (expected is exactly GNOME's "one empty at the end")
              if viewedEmpty and viewedEmpty > expected and not taken[expected] then
                renumber(viewedEmpty, expected)
              end
            end
            return function()
              if pending then return end
              pending = true
              hl.timer(compact, { timeout = 200, type = "oneshot" })
            end
          end)()
        '';
      };

      /*
        Schedule a check for gaps in workspace numbers when a window closes,
        moves to another workspace, or a workspace disappears.
        Use window.destroy so the check runs after the window is gone.
      */
      on = [
        {
          _args = [
            "window.destroy"
            (lua "function() wsCompact() end")
          ];
        }
        {
          _args = [
            "window.move_to_workspace"
            (lua "function() wsCompact() end")
          ];
        }
        {
          _args = [
            "workspace.removed"
            (lua "function() wsCompact() end")
          ];
        }
      ];
    };
  };
}
