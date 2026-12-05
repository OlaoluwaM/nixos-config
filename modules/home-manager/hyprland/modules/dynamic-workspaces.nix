{ config, lib, ... }:
let
  # Local copy used by wsCompact and the event handlers below.
  # keybindings.nix keeps its own copy for its binds; small duplication
  # between sibling modules is fine, cross-module coupling is not.
  lua = lib.generators.mkLuaInline;
in
{
  config = lib.mkIf config.local.hyprland.enable {
    wayland.windowManager.hyprland.settings = {
      # GNOME lets a swipe continue past the last workspace into a fresh
      # empty one; with the wsCompact collapser below, that swipe-created
      # workspace IS the dynamic model's trailing empty slot.
      config.gestures.workspace_swipe_create_new = true;

      # GNOME-style dynamic workspaces, compositor half (the bar's widget
      # half reads the same state through the shell's wsDynamic mode).
      # Keeps occupied workspaces contiguous from 1 by renumbering them
      # (hl.dsp.workspace.change_id, 0.56+) rather than moving windows, so
      # a shifted workspace keeps its tiling layout and its identity --
      # which is what a workspace screen-share follows, so a stream of it
      # survives the shift. The bar hears each renumber as the
      # changeworkspaceid event, which the fork's CompositorHyprland
      # already refreshes on.
      #
      # Like GNOME, the empty workspace you are looking at stays put: if
      # you close the last window on a middle workspace, nothing slides in.
      # Its number is still taken, so the pass stops there; once you leave,
      # Hyprland drops the empty workspace, workspace.removed fires, and
      # the next pass shifts everything above it down. An empty workspace
      # you land on past the trailing slot (Super+5 with two occupied) is
      # renumbered into that slot, GNOME's "one empty at the end".
      #
      # Runs in-process via hl.dispatch (verified live: dispatcher objects
      # are invocable through hl.dispatch even though binds are their usual
      # home), so no hyprctl child processes and no external daemon.
      #
      # Deliberately inert with more than one monitor showing normal
      # workspaces: Hyprland gives every monitor its own global workspace
      # ids, so a global 1..N compaction would drag windows across
      # monitors. Single-monitor is this laptop's daily reality; revisit
      # the per-monitor id allocation if a dock becomes permanent.
      #
      # The 200ms one-shot timer coalesces event bursts (closing a window
      # fires several events). Renumbering fires none of the events below,
      # so a pass never re-triggers itself.
      #
      # Since 0.57 special workspaces have no number, so their ws.id is
      # nil rather than negative; the nil check keeps `ws.id > 0` from
      # raising and aborting the whole pass while a scratchpad exists.
      # change_id refuses a number any workspace holds, hence the `taken`
      # table: Hyprland only keeps an empty workspace while it is the one
      # being viewed, or if a workspace rule makes it persistent (none
      # here), so a taken target means "the viewed empty one".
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

      on = [
        # The three ways a workspace can lose its last window. window.destroy
        # rather than window.close: close is the request, destroy the unmap.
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
