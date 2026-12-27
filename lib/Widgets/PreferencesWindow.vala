// Modified for Dejmon Dock by Miroslav Fotyi (Dejmon). Modifications released 2026-12-24; attribution updated 2026-12-27.
//
// Copyright (C) 2014 Rico Tzschichholz
//
// This file is part of Plank.
//
// Plank is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// Plank is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with this program.  If not, see <http://www.gnu.org/licenses/>.
//

namespace Plank {
  [GtkTemplate (ui = "/net/launchpad/plank/ui/preferences.ui")]
  public class PreferencesWindow : Gtk.Window {
    /**
     * The controller for this dock.
     */
    public DockController controller { get; construct set; }

    DockPreferences prefs;

    bool refreshing_display_plugs = false;

    [GtkChild]
    unowned Gtk.ComboBoxText cb_language;

    GLib.Settings language_settings;

    [GtkChild]
    unowned Gtk.Grid grid_general;

    [GtkChild]
    unowned Gtk.Grid grid_appearance;

    GLib.Settings dock_icon_settings;


    [GtkChild]
    unowned Gtk.ComboBoxText cb_theme;
    [GtkChild]
    unowned Gtk.ComboBoxText cb_hidemode;
    [GtkChild]
    unowned Gtk.ComboBoxText cb_display_plug;
    [GtkChild]
    unowned Gtk.ComboBoxText cb_position;
    [GtkChild]
    unowned Gtk.ComboBoxText cb_area_mode;
    [GtkChild]
    unowned Gtk.ComboBoxText cb_alignment;
    [GtkChild]
    unowned Gtk.ComboBoxText cb_items_alignment;

    [GtkChild]
    unowned Gtk.SpinButton sp_hide_delay;
    [GtkChild]
    unowned Gtk.SpinButton sp_unhide_delay;
    [GtkChild]
    unowned Gtk.SpinButton sp_preview_delay;
    [GtkChild]
    unowned Gtk.SpinButton sp_preview_size;
    [GtkChild]
    unowned Gtk.Scale s_offset;
    [GtkChild]
    unowned Gtk.Scale s_active_display_polling_interval;
    [GtkChild]
    unowned Gtk.Scale s_zoom_percent;

    [GtkChild]
    unowned Gtk.Adjustment adj_hide_delay;
    [GtkChild]
    unowned Gtk.Adjustment adj_unhide_delay;
    [GtkChild]
    unowned Gtk.Adjustment adj_preview_delay;
    [GtkChild]
    unowned Gtk.Adjustment adj_preview_size;
    [GtkChild]
    unowned Gtk.Adjustment adj_iconsize;
    [GtkChild]
    unowned Gtk.Adjustment adj_gapsize;
    [GtkChild]
    unowned Gtk.Adjustment adj_offset;
    [GtkChild]
    unowned Gtk.Adjustment adj_active_display_polling_interval;
    [GtkChild]
    unowned Gtk.Adjustment adj_zoom_percent;

    [GtkChild]
    unowned Gtk.Switch sw_hide;
    [GtkChild]
    unowned Gtk.Switch sw_primary_display;
    [GtkChild]
    unowned Gtk.Switch sw_active_display;
    [GtkChild]
    unowned Gtk.Switch sw_workspace_only;
    [GtkChild]
    unowned Gtk.Switch sw_show_unpinned;
    [GtkChild]

    unowned Gtk.Switch sw_lock_items;
    [GtkChild]
    unowned Gtk.Switch sw_group_merge;
    [GtkChild]
    unowned Gtk.Switch sw_group_merge_ctrl;
    [GtkChild]
    unowned Gtk.Switch sw_tooltips_enabled;
    [GtkChild]
    unowned Gtk.Switch sw_previews_enabled;
    [GtkChild]
    unowned Gtk.Switch sw_anchor_docklets;
    [GtkChild]
    unowned Gtk.Switch sw_anchor_files;
    [GtkChild]
    unowned Gtk.Switch sw_pressure_reveal;
    [GtkChild]
    unowned Gtk.Switch sw_zoom_enabled;
    [GtkChild]
    unowned Gtk.Switch sw_bring_to_workspace;
    [GtkChild]
    unowned Gtk.Switch sw_monitor_only;

    [GtkChild]
    unowned Gtk.IconView view_docklets;

    public PreferencesWindow (DockController controller) {
      Object (controller: controller);
    }

    construct
    {
      var title = _("Preferences");

      prefs = controller.prefs;
      init_language_tab ();
      init_icon_selector ();
      init_general_controls ();
      btn_development_certificate.clicked.connect (show_development_certificate);

      init_dock_tab ();
      init_docklets_tab ();
      connect_signals ();

      notify["controller"].connect (controller_changed);
    }






    void reset_dejmon_settings () {
      var dialog = new Gtk.MessageDialog (
        this, Gtk.DialogFlags.MODAL, Gtk.MessageType.WARNING,
        Gtk.ButtonsType.YES_NO, "%s",
        _("Reset all dock settings, launchers and groups? A safety backup will be created."));

      var response = dialog.run ();
      dialog.destroy ();

      if (response == Gtk.ResponseType.YES)
        restart_dejmon_dock ("--reset-defaults");
    }

    void restart_dejmon_dock (string source) {
      try {
        var script = GLib.resources_lookup_data (
          "/net/launchpad/plank/scripts/dejmon-backup.py",
          GLib.ResourceLookupFlags.NONE);

        string executable = FileUtils.read_link ("/proc/self/exe");

        string[] command = {
          "python3", "-c", (string) script.get_data (),
          "restart", ((int) Posix.getpid ()).to_string (),
          executable, source
        };

        Process.spawn_async (null, command, null,
          SpawnFlags.SEARCH_PATH, null, null);

        GLib.Application.get_default ().quit ();

      } catch (Error e) {
        var dialog = new Gtk.MessageDialog (
          this, Gtk.DialogFlags.MODAL, Gtk.MessageType.ERROR,
          Gtk.ButtonsType.OK, "%s", e.message);
        dialog.run ();
        dialog.destroy ();
      }
    }

    void restore_dejmon_backup () {
      var chooser = new Gtk.FileChooserDialog (
        _("Restore backup"), this, Gtk.FileChooserAction.OPEN,
        _("Cancel"), Gtk.ResponseType.CANCEL,
        _("Open"), Gtk.ResponseType.ACCEPT);

      var filter = new Gtk.FileFilter ();
      filter.set_name ("ZIP");
      filter.add_pattern ("*.zip");
      chooser.add_filter (filter);

      if (chooser.run () != Gtk.ResponseType.ACCEPT) {
        chooser.destroy ();
        return;
      }

      var filename = chooser.get_filename ();
      chooser.destroy ();

      try {
        var script = GLib.resources_lookup_data (
          "/net/launchpad/plank/scripts/dejmon-backup.py",
          GLib.ResourceLookupFlags.NONE);

        string[] command = {
          "python3", "-c", (string) script.get_data (),
          "validate", filename
        };

        string output;
        string errors;
        int status;

        Process.spawn_sync (null, command, null,
          SpawnFlags.SEARCH_PATH, null,
          out output, out errors, out status);

        Process.check_wait_status (status);

      } catch (Error e) {
        var error_dialog = new Gtk.MessageDialog (
          this, Gtk.DialogFlags.MODAL, Gtk.MessageType.ERROR,
          Gtk.ButtonsType.OK, "%s", _("Invalid backup"));
        error_dialog.run ();
        error_dialog.destroy ();
        return;
      }

      var dialog = new Gtk.MessageDialog (
        this, Gtk.DialogFlags.MODAL, Gtk.MessageType.QUESTION,
        Gtk.ButtonsType.YES_NO, "%s",
        _("Restore settings and restart the dock? A safety backup will be created."));

      var response = dialog.run ();
      dialog.destroy ();

      if (response == Gtk.ResponseType.YES)
        restart_dejmon_dock (filename);
    }

    void create_dejmon_backup () {
      var chooser = new Gtk.FileChooserDialog (
        _("Create backup"), this, Gtk.FileChooserAction.SAVE,
        _("Cancel"), Gtk.ResponseType.CANCEL,
        _("Save"), Gtk.ResponseType.ACCEPT);

      chooser.set_do_overwrite_confirmation (true);
      chooser.set_current_name ("Dejmon-Dock-" +
        new DateTime.now_local ().format ("%Y%m%d-%H%M%S") + ".zip");

      if (chooser.run () != Gtk.ResponseType.ACCEPT) {
        chooser.destroy ();
        return;
      }

      var filename = chooser.get_filename ();
      chooser.destroy ();

      string result;
      var message_type = Gtk.MessageType.INFO;

      try {
        var script = GLib.resources_lookup_data (
          "/net/launchpad/plank/scripts/dejmon-backup.py",
          GLib.ResourceLookupFlags.NONE);

        string[] command = {
          "python3", "-c", (string) script.get_data (),
          "backup", filename
        };

        string output;
        string errors;
        int status;

        Process.spawn_sync (null, command, null,
          SpawnFlags.SEARCH_PATH, null,
          out output, out errors, out status);

        Process.check_wait_status (status);
        result = _("Backup created successfully") + "\n" + filename;
      } catch (Error e) {
        message_type = Gtk.MessageType.ERROR;
        result = _("Backup failed") + "\n" + e.message;
      }

      var dialog = new Gtk.MessageDialog (
        this, Gtk.DialogFlags.MODAL, message_type,
        Gtk.ButtonsType.OK, "%s", result);
      dialog.run ();
      dialog.destroy ();
    }

    [GtkChild]
    unowned Gtk.Button btn_development_certificate;

    void show_development_certificate () {
      var dialog = new Gtk.Dialog ();
      dialog.set_title (_("Development certificate"));
      dialog.set_transient_for (this);
      dialog.set_modal (true);
      dialog.set_destroy_with_parent (true);
      dialog.set_position (Gtk.WindowPosition.CENTER_ON_PARENT);

      try {
        var pixbuf = new Gdk.Pixbuf.from_resource_at_scale (
          "/net/launchpad/plank/images/dejmon-development-certificate.png",
          1050, 700, true);
        var image = new Gtk.Image.from_pixbuf (pixbuf);
        dialog.get_content_area ().pack_start (image, true, true, 0);
      } catch (GLib.Error e) {
        dialog.get_content_area ().add (new Gtk.Label (e.message));
      }

      dialog.add_button (_("Close"), Gtk.ResponseType.CLOSE);
      dialog.response.connect (() => dialog.destroy ());
      dialog.show_all ();
    }

    void init_general_controls () {
      var label = new Gtk.Label (_("Show Dejmon Dock icon"));
      label.halign = Gtk.Align.START;

      var toggle = new Gtk.Switch ();
      toggle.halign = Gtk.Align.START;
      toggle.active = prefs.ShowDockItem;

      var position_label = new Gtk.Label (_("Main icon position"));
      position_label.halign = Gtk.Align.START;

      var position = new Gtk.ComboBoxText ();
      position.append ("first", _("Beginning of dock"));
      position.append ("last", _("End of dock"));
      position.active_id = prefs.DockItemFirst ? "first" : "last";
      position.sensitive = prefs.ShowDockItem;

      toggle.notify["active"].connect (() => {
        prefs.ShowDockItem = toggle.active;
        position.sensitive = toggle.active;
      });

      position.changed.connect (() => {
        prefs.DockItemFirst = position.active_id == "first";
      });

      grid_general.attach (label, 0, 1, 1, 1);
      grid_general.attach (toggle, 1, 1, 1, 1);
      grid_general.attach (position_label, 0, 2, 1, 1);
      grid_general.attach (position, 1, 2, 1, 1);

      var separator = new Gtk.Separator (Gtk.Orientation.HORIZONTAL);
      grid_general.attach (separator, 0, 3, 2, 1);

      var backup_button = new Gtk.Button.with_label (_("Create backup"));
      backup_button.clicked.connect (() => create_dejmon_backup ());
      grid_general.attach (backup_button, 0, 4, 2, 1);


      var restore_button = new Gtk.Button.with_label (_("Restore backup"));
      restore_button.clicked.connect (() => restore_dejmon_backup ());
      grid_general.attach (restore_button, 0, 5, 2, 1);

      var restart_button = new Gtk.Button.with_label (_("Restart dock"));
      restart_button.clicked.connect (() => restart_dejmon_dock (""));
      grid_general.attach (restart_button, 0, 6, 2, 1);


      var reset_button = new Gtk.Button.with_label (_("Restore default settings"));
      reset_button.clicked.connect (() => reset_dejmon_settings ());
      grid_general.attach (reset_button, 0, 7, 2, 1);

      var autostart_label = new Gtk.Label (_("Start automatically after login"));
      autostart_label.halign = Gtk.Align.START;

      var autostart_switch = new Gtk.Switch ();
      autostart_switch.halign = Gtk.Align.START;

      var autostart_file = Path.build_filename (
        Environment.get_user_config_dir (), "autostart",
        "dejmon-dock.desktop");

      autostart_switch.active = FileUtils.test (
        autostart_file, FileTest.EXISTS);

      autostart_switch.notify["active"].connect (() => {
        try {
          if (autostart_switch.active) {
            var executable = FileUtils.read_link ("/proc/self/exe");

            string command = "\"" + executable + "\"";
            string[] variables = {
              "GSETTINGS_SCHEMA_DIR",
              "DEJMON_LOCALEDIR",
              "PLANK_DOCKLET_DIRS"
            };

            foreach (var variable in variables) {
              var value = Environment.get_variable (variable);
              if (value != null)
                command = "\"" + variable + "=" + value + "\" " + command;
            }

            var entry = new KeyFile ();
            entry.set_string ("Desktop Entry", "Type", "Application");
            entry.set_string ("Desktop Entry", "Name", "Dejmon Dock");
            entry.set_string ("Desktop Entry", "Exec",
              "/usr/bin/env " + command);
            entry.set_boolean ("Desktop Entry", "Terminal", false);
            entry.set_boolean ("Desktop Entry",
              "X-GNOME-Autostart-enabled", true);

            DirUtils.create_with_parents (
              Path.get_dirname (autostart_file), 0700);

            FileUtils.set_contents (autostart_file, entry.to_data ());

          } else if (FileUtils.test (autostart_file, FileTest.EXISTS)) {
            File.new_for_path (autostart_file).delete ();
          }
        } catch (Error e) {
          var dialog = new Gtk.MessageDialog (
            this, Gtk.DialogFlags.MODAL, Gtk.MessageType.ERROR,
            Gtk.ButtonsType.OK, "%s", e.message);
          dialog.run ();
          dialog.destroy ();
        }
      });

      grid_general.attach (autostart_label, 0, 8, 1, 1);
      grid_general.attach (autostart_switch, 1, 8, 1, 1);

      grid_general.show_all ();
    }

    void init_icon_selector () {
      dock_icon_settings = create_settings ("net.launchpad.plank");

      var frame = new Gtk.Frame (_("Dejmon Dock icon"));
      var grid = new Gtk.Grid ();
      grid.column_spacing = 12;
      grid.row_spacing = 8;
      grid.border_width = 8;
      grid.column_homogeneous = true;

      Gtk.RadioButton? first = null;

      for (int i = 1; i <= 8; i++) {
        int number = i;
        var button = new Gtk.RadioButton.from_widget (first);

        if (first == null)
          first = button;

        button.set_mode (false);

        var box = new Gtk.Box (Gtk.Orientation.VERTICAL, 3);
        var image = new Gtk.Image.from_pixbuf (
          DrawingService.load_icon (
            PlankDockItem.icon_uri (number), 64, 64));

        box.pack_start (image, false, false, 0);
        box.pack_start (new Gtk.Label (
          number.to_string ()), false, false, 0);

        button.add (box);
        button.active = number == dock_icon_settings.get_int ("dock-icon");

        button.toggled.connect (() => {
          if (button.active) {
            PlankDockItem.get_instance ().apply_dejmon_icon (number);
            dock_icon_settings.set_int ("dock-icon", number);
            controller.window.queue_draw ();
          }
        });

        grid.attach (button, (i - 1) % 4, (i - 1) / 4, 1, 1);
      }

      frame.add (grid);
      grid_appearance.attach (frame, 0, 10, 4, 1);
      frame.show_all ();
    }

    void init_language_tab () {
      language_settings = create_settings ("net.launchpad.plank");
      cb_language.append ("system", _("System default"));
      cb_language.append ("id", "Bahasa Indonesia");
      cb_language.append ("ms", "Bahasa Melayu");
      cb_language.append ("bs", "Bosanski");
      cb_language.append ("ca", "Català");
      cb_language.append ("da", "Dansk");
      cb_language.append ("de", "Deutsch");
      cb_language.append ("et", "Eesti");
      cb_language.append ("en", "English");
      cb_language.append ("en_AU", "English (Australia)");
      cb_language.append ("en_CA", "English (Canada)");
      cb_language.append ("en_GB", "English (UK)");
      cb_language.append ("es", "Español");
      cb_language.append ("eo", "Esperanto");
      cb_language.append ("eu", "Euskara");
      cb_language.append ("fil", "Filipino");
      cb_language.append ("fr", "Français");
      cb_language.append ("ga", "Gaeilge");
      cb_language.append ("gl", "Galego");
      cb_language.append ("gd", "Gàidhlig");
      cb_language.append ("hr", "Hrvatski");
      cb_language.append ("it", "Italiano");
      cb_language.append ("sw", "Kiswahili");
      cb_language.append ("ku", "Kurdî");
      cb_language.append ("lv", "Latviešu");
      cb_language.append ("lt", "Lietuvių");
      cb_language.append ("hu", "Magyar");
      cb_language.append ("nl", "Nederlands");
      cb_language.append ("nb", "Norsk bokmål");
      cb_language.append ("nn", "Norsk nynorsk");
      cb_language.append ("uz", "Oʻzbekcha");
      cb_language.append ("pl", "Polski");
      cb_language.append ("pt", "Português");
      cb_language.append ("pt_BR", "Português (Brasil)");
      cb_language.append ("ro", "Română");
      cb_language.append ("sq", "Shqip");
      cb_language.append ("sk", "Slovenčina");
      cb_language.append ("sl", "Slovenščina");
      cb_language.append ("sr_CS", "Srpski (CS)");
      cb_language.append ("fi", "Suomi");
      cb_language.append ("sv", "Svenska");
      cb_language.append ("kab", "Taqbaylit");
      cb_language.append ("vi", "Tiếng Việt");
      cb_language.append ("tr", "Türkçe");
      cb_language.append ("sma", "Åarjelsaemien");
      cb_language.append ("cs", "Čeština");
      cb_language.append ("szl", "Ślōnskŏ");
      cb_language.append ("el", "Ελληνικά");
      cb_language.append ("be", "Беларуская");
      cb_language.append ("bg", "Български");
      cb_language.append ("ru", "Русский");
      cb_language.append ("sr", "Српски");
      cb_language.append ("uk", "Українська");
      cb_language.append ("he", "עברית");
      cb_language.append ("ur", "اردو");
      cb_language.append ("ar", "العربية");
      cb_language.append ("fa", "فارسی");
      cb_language.append ("ckb", "کوردی");
      cb_language.append ("ne", "नेपाली");
      cb_language.append ("mr", "मराठी");
      cb_language.append ("hi", "हिन्दी");
      cb_language.append ("bn", "বাংলা");
      cb_language.append ("pa", "ਪੰਜਾਬੀ");
      cb_language.append ("ta", "தமிழ்");
      cb_language.append ("te", "తెలుగు");
      cb_language.append ("ml", "മലയാളം");
      cb_language.append ("th", "ไทย");
      cb_language.append ("ka", "ქართული");
      cb_language.append ("am", "አማርኛ");
      cb_language.append ("ja", "日本語");
      cb_language.append ("zh_CN", "简体中文");
      cb_language.append ("zh_TW", "繁體中文");
      cb_language.append ("ko", "한국어");
      if (!cb_language.set_active_id (language_settings.get_string ("language")))
        cb_language.set_active_id ("system");
      cb_language.changed.connect (() => {
        var selected = cb_language.get_active_id ();
        if (selected != null && language_settings.set_string ("language", selected)) {
          GLib.Settings.sync ();
          var dialog = new Gtk.MessageDialog (
            this, Gtk.DialogFlags.MODAL,
            Gtk.MessageType.INFO, Gtk.ButtonsType.OK,
            _("The language change will take effect after restarting Dejmon Dock."));
          dialog.run ();
          dialog.destroy ();
        }
      });
    }

    void controller_changed () {
      disconnect_signals ();

      prefs = controller.prefs;

      init_dock_tab ();
      connect_signals ();
    }

    public override bool key_press_event (Gdk.EventKey event) {
      if (event.keyval == Gdk.Key.Escape)
        hide ();

      return base.key_press_event (event);
    }

    void prefs_changed (Object o, ParamSpec prop) {
      switch (prop.name) {
      case "Alignment":
        cb_alignment.active_id = ((int) prefs.Alignment).to_string ();
        break;
      case "CurrentWorkspaceOnly":
        sw_workspace_only.set_active (prefs.CurrentWorkspaceOnly);
        break;
      case "BringToCurrentWorkspace":
        sw_bring_to_workspace.set_active (prefs.BringToCurrentWorkspace);
        break;
      case "RestrictToMonitor":
        sw_monitor_only.set_active (prefs.RestrictToMonitor);
        break;
      case "IconSize":
        adj_iconsize.value = prefs.IconSize;
        break;
      case "GapSize":
        adj_gapsize.value = prefs.GapSize;
        break;
      case "ItemsAlignment":
        cb_items_alignment.active_id = ((int) prefs.ItemsAlignment).to_string ();
        break;
      case "HideMode":
        var hide_none = (prefs.HideMode != HideType.NONE);
        sw_hide.set_active (hide_none);
        if (!hide_none)
          cb_hidemode.active_id = ((int) prefs.HideMode).to_string ();
        break;

      case "GroupMerge":
        sw_group_merge.set_active (prefs.GroupMerge);
        sw_group_merge_ctrl.sensitive = prefs.GroupMerge;
        break;
      case "GroupMergeCtrl":
        sw_group_merge_ctrl.set_active (prefs.GroupMergeCtrl);
        break;
      case "LockItems":
        sw_lock_items.set_active (prefs.LockItems);
        break;
      case "TooltipsEnabled":
        sw_tooltips_enabled.set_active (prefs.TooltipsEnabled);
        break;
      case "PreviewsEnabled":
        sw_previews_enabled.set_active (prefs.PreviewsEnabled);
        break;
      case "PreviewDelay":
        adj_preview_delay.value = prefs.PreviewDelay;
        break;
      case "PreviewSize":
        adj_preview_size.value = prefs.PreviewSize;
        break;
      case "AnchorDocklets":
        sw_anchor_docklets.set_active (prefs.AnchorDocklets);
        break;
      case "AnchorFiles":
        sw_anchor_files.set_active (prefs.AnchorFiles);
        break;
      case "Monitor":
        var pos = 0;
        foreach (unowned string plug_name in Plank.PositionManager.get_monitor_plug_names (get_screen ())) {
          if (plug_name == prefs.Monitor)
            cb_display_plug.set_active (pos);
          pos++;
        }
        break;
      case "Offset":
        adj_offset.value = prefs.Offset;
        break;
      case "PinnedOnly":
        sw_show_unpinned.set_active (!prefs.PinnedOnly);
        break;
      case "Position":
        cb_position.active_id = ((int) prefs.Position).to_string ();
        break;
      case "AreaMode":
        cb_area_mode.active_id = ((int) prefs.AreaMode).to_string ();
        break;
      case "PressureReveal":
        sw_pressure_reveal.set_active (prefs.PressureReveal);
        break;
      case "Theme":
        var pos = 0;
        foreach (unowned string theme in Plank.Theme.get_theme_list ()) {
          if (theme == prefs.Theme)
            cb_theme.set_active (pos);
          pos++;
        }
        break;
      case "HideDelay":
        adj_hide_delay.value = prefs.HideDelay;
        break;
      case "UnhideDelay":
        adj_unhide_delay.value = prefs.UnhideDelay;
        break;
      case "ZoomEnabled":
        sw_zoom_enabled.set_active (prefs.ZoomEnabled);
        break;
      case "ZoomPercent":
        adj_zoom_percent.value = prefs.ZoomPercent;
        break;
      case "ActiveDisplay":
        sw_active_display.set_active (prefs.ActiveDisplay);
        break;
      case "ActiveDisplayPollingInterval":
        adj_active_display_polling_interval.value = prefs.ActiveDisplayPollingInterval;
        break;
      // Ignored settings
      case "DockItems":
        break;
      default:
        warning ("%s not supported", prop.name);
        break;
      }
    }

    void theme_changed (Gtk.ComboBox widget) {
      prefs.Theme = ((Gtk.ComboBoxText) widget).get_active_text ();
    }

    void hidemode_changed (Gtk.ComboBox widget) {
      prefs.HideMode = (HideType) int.parse (widget.get_active_id ());
    }

    void position_changed (Gtk.ComboBox widget) {
      prefs.Position = (Gtk.PositionType) int.parse (widget.get_active_id ());
    }

    void area_mode_changed (Gtk.ComboBox widget) {
      prefs.AreaMode = (AreaType) int.parse (widget.get_active_id ());
    }

    void alignment_changed (Gtk.ComboBox widget) {
      prefs.Alignment = (Gtk.Align) int.parse (widget.get_active_id ());
      cb_items_alignment.sensitive = (prefs.Alignment == Gtk.Align.FILL);
      s_offset.sensitive = (prefs.Alignment == Gtk.Align.CENTER);
    }

    void items_alignment_changed (Gtk.ComboBox widget) {
      prefs.ItemsAlignment = (Gtk.Align) int.parse (widget.get_active_id ());
    }

    void hide_toggled (GLib.Object widget, ParamSpec param) {
      if (((Gtk.Switch) widget).get_active ()) {
        prefs.HideMode = HideType.INTELLIGENT;
        cb_hidemode.sensitive = true;
        sp_hide_delay.sensitive = true;
        sp_unhide_delay.sensitive = true;
        sw_pressure_reveal.sensitive = true;
      } else {
        prefs.HideMode = HideType.NONE;
        cb_hidemode.sensitive = false;
        sp_hide_delay.sensitive = false;
        sp_unhide_delay.sensitive = false;
        sw_pressure_reveal.sensitive = false;
      }
    }

    void primary_display_toggled (GLib.Object widget, ParamSpec param) {
      if (((Gtk.Switch) widget).get_active ()) {
        prefs.Monitor = "";
        cb_display_plug.sensitive = false;
        sw_active_display.set_active (false);
        s_active_display_polling_interval.sensitive = false;
      } else {
        prefs.Monitor = cb_display_plug.get_active_text ();
        if (!sw_active_display.get_active ()) {
          cb_display_plug.sensitive = true;
        }
      }
    }

    void workspace_only_toggled (GLib.Object widget, ParamSpec param) {
      prefs.CurrentWorkspaceOnly = ((Gtk.Switch) widget).get_active ();
    }

    void bring_to_workspace_toggled (GLib.Object widget, ParamSpec param) {
      prefs.BringToCurrentWorkspace = ((Gtk.Switch) widget).get_active ();
    }

    void monitor_only_toggled (GLib.Object widget, ParamSpec param) {
      prefs.RestrictToMonitor = ((Gtk.Switch) widget).get_active ();
    }

    void show_unpinned_toggled (GLib.Object widget, ParamSpec param) {
      prefs.PinnedOnly = !((Gtk.Switch) widget).get_active ();
    }


    void group_merge_toggled (GLib.Object widget, ParamSpec param) {
      prefs.GroupMerge = sw_group_merge.get_active ();
      sw_group_merge_ctrl.sensitive = prefs.GroupMerge;
    }

    void group_merge_ctrl_toggled (GLib.Object widget, ParamSpec param) {
      prefs.GroupMergeCtrl = sw_group_merge_ctrl.get_active ();
    }

    void lock_items_toggled (GLib.Object widget, ParamSpec param) {
      prefs.LockItems = ((Gtk.Switch) widget).get_active ();
    }

    void tooltips_enabled_toggled (GLib.Object widget, ParamSpec param) {
      prefs.TooltipsEnabled = ((Gtk.Switch) widget).get_active ();
    }

    void previews_enabled_toggled (GLib.Object widget, ParamSpec param) {
      var active = ((Gtk.Switch) widget).get_active ();
      prefs.PreviewsEnabled = active;
      sp_preview_delay.sensitive = active;
      sp_preview_size.sensitive = active;
    }

    void anchor_docklets_toggled (GLib.Object widget, ParamSpec param) {
      prefs.AnchorDocklets = ((Gtk.Switch) widget).get_active ();
    }

    void anchor_files_toggled (GLib.Object widget, ParamSpec param) {
      prefs.AnchorFiles = ((Gtk.Switch) widget).get_active ();
    }

    void pressure_reveal_toggled (GLib.Object widget, ParamSpec param) {
      prefs.PressureReveal = ((Gtk.Switch) widget).get_active ();
    }

    void zoom_enabled_toggled (GLib.Object widget, ParamSpec param) {
      if (((Gtk.Switch) widget).get_active ()) {
        prefs.ZoomEnabled = true;
        s_zoom_percent.sensitive = true;
      } else {
        prefs.ZoomEnabled = false;
        s_zoom_percent.sensitive = false;
      }
    }

    void iconsize_changed (Gtk.Adjustment adj) {
      prefs.IconSize = (int) adj.value;
    }

    void gapsize_changed (Gtk.Adjustment adj) {
      prefs.GapSize = (int) adj.value;
    }

    void offset_changed (Gtk.Adjustment adj) {
      prefs.Offset = (int) adj.value;
    }

    void hide_delay_changed (Gtk.Adjustment adj) {
      prefs.HideDelay = (int) adj.value;
    }

    void unhide_delay_changed (Gtk.Adjustment adj) {
      prefs.UnhideDelay = (int) adj.value;
    }

    void preview_delay_changed (Gtk.Adjustment adj) {
      prefs.PreviewDelay = (uint) adj.value;
    }

    void preview_size_changed (Gtk.Adjustment adj) {
      prefs.PreviewSize = (int) adj.value;
    }

    void zoom_percent_changed (Gtk.Adjustment adj) {
      prefs.ZoomPercent = (int) adj.value;
    }

    void monitor_changed (Gtk.ComboBox widget) {
      prefs.Monitor = ((Gtk.ComboBoxText) widget).get_active_text ();
    }

    void active_display_toggled (GLib.Object widget, ParamSpec param) {
      var active = ((Gtk.Switch) widget).get_active ();
      prefs.ActiveDisplay = active;

      if (active) {
        sw_primary_display.set_active (false);
        prefs.Monitor = cb_display_plug.get_active_text ();
        cb_display_plug.sensitive = false;
        s_active_display_polling_interval.sensitive = true;
      } else {
        if (!sw_primary_display.get_active ()) {
          cb_display_plug.sensitive = true;
        }
        s_active_display_polling_interval.sensitive = false;
      }
    }

    void active_display_polling_interval_changed (Gtk.Adjustment adj) {
      prefs.ActiveDisplayPollingInterval = (uint) adj.value;
    }

    void refresh_display_plugs () {
      if (refreshing_display_plugs)
        return;

      refreshing_display_plugs = true;

      string current_monitor = prefs.Monitor;
      int selected_pos = -1;

      cb_display_plug.remove_all ();

      var pos = 0;
      foreach (unowned string plug_name in Plank.PositionManager.get_monitor_plug_names (get_screen ())) {
        cb_display_plug.append ("%i".printf (pos), plug_name);
        if (plug_name == current_monitor)
          selected_pos = pos;
        pos++;
      }

      if (selected_pos >= 0) {
        cb_display_plug.set_active (selected_pos);
      } else if (current_monitor == "") {
        cb_display_plug.set_active (0);
      } else {
        cb_display_plug.set_active (0);
        prefs.Monitor = "";
        sw_primary_display.set_active (true);
      }

      bool should_be_sensitive = (prefs.Monitor != "" && !prefs.ActiveDisplay);
      cb_display_plug.sensitive = should_be_sensitive;

      refreshing_display_plugs = false;
    }

    void connect_signals () {
      prefs.notify.connect (prefs_changed);

      unowned Gdk.Screen screen = get_screen ();
      screen.monitors_changed.connect (refresh_display_plugs);

      cb_theme.changed.connect (theme_changed);
      cb_hidemode.changed.connect (hidemode_changed);
      cb_position.changed.connect (position_changed);
      cb_area_mode.changed.connect (area_mode_changed);
      adj_hide_delay.value_changed.connect (hide_delay_changed);
      adj_unhide_delay.value_changed.connect (unhide_delay_changed);
      cb_display_plug.changed.connect (monitor_changed);
      adj_iconsize.value_changed.connect (iconsize_changed);
      adj_gapsize.value_changed.connect (gapsize_changed);
      adj_offset.value_changed.connect (offset_changed);
      adj_zoom_percent.value_changed.connect (zoom_percent_changed);
      sw_hide.notify["active"].connect (hide_toggled);
      sw_primary_display.notify["active"].connect (primary_display_toggled);
      sw_active_display.notify["active"].connect (active_display_toggled);
      adj_active_display_polling_interval.value_changed.connect (active_display_polling_interval_changed);
      sw_workspace_only.notify["active"].connect (workspace_only_toggled);
      sw_bring_to_workspace.notify["active"].connect (bring_to_workspace_toggled);
      sw_monitor_only.notify["active"].connect (monitor_only_toggled);
      sw_show_unpinned.notify["active"].connect (show_unpinned_toggled);
      sw_lock_items.notify["active"].connect (lock_items_toggled);
      sw_group_merge.notify["active"].connect (group_merge_toggled);
      sw_group_merge_ctrl.notify["active"].connect (group_merge_ctrl_toggled);
      sw_tooltips_enabled.notify["active"].connect (tooltips_enabled_toggled);
      sw_previews_enabled.notify["active"].connect (previews_enabled_toggled);
      adj_preview_delay.value_changed.connect (preview_delay_changed);
      adj_preview_size.value_changed.connect (preview_size_changed);
      sw_anchor_docklets.notify["active"].connect (anchor_docklets_toggled);
      sw_anchor_files.notify["active"].connect (anchor_files_toggled);
      sw_pressure_reveal.notify["active"].connect (pressure_reveal_toggled);
      sw_zoom_enabled.notify["active"].connect (zoom_enabled_toggled);
      cb_alignment.changed.connect (alignment_changed);
      cb_items_alignment.changed.connect (items_alignment_changed);
    }

    void disconnect_signals () {
      prefs.notify.disconnect (prefs_changed);

      unowned Gdk.Screen screen = get_screen ();
      screen.monitors_changed.disconnect (refresh_display_plugs);

      cb_theme.changed.disconnect (theme_changed);
      cb_hidemode.changed.disconnect (hidemode_changed);
      cb_position.changed.disconnect (position_changed);
      cb_area_mode.changed.disconnect (area_mode_changed);
      adj_hide_delay.value_changed.disconnect (hide_delay_changed);
      adj_unhide_delay.value_changed.disconnect (unhide_delay_changed);
      cb_display_plug.changed.disconnect (monitor_changed);
      adj_iconsize.value_changed.disconnect (iconsize_changed);
      adj_gapsize.value_changed.disconnect (gapsize_changed);
      adj_offset.value_changed.disconnect (offset_changed);
      adj_zoom_percent.value_changed.disconnect (zoom_percent_changed);
      sw_hide.notify["active"].disconnect (hide_toggled);
      sw_primary_display.notify["active"].disconnect (primary_display_toggled);
      sw_active_display.notify["active"].disconnect (active_display_toggled);
      adj_active_display_polling_interval.value_changed.disconnect (active_display_polling_interval_changed);
      sw_workspace_only.notify["active"].disconnect (workspace_only_toggled);
      sw_bring_to_workspace.notify["active"].disconnect (bring_to_workspace_toggled);
      sw_monitor_only.notify["active"].disconnect (monitor_only_toggled);
      sw_show_unpinned.notify["active"].disconnect (show_unpinned_toggled);
      sw_lock_items.notify["active"].disconnect (lock_items_toggled);
      sw_group_merge.notify["active"].disconnect (group_merge_toggled);
      sw_group_merge_ctrl.notify["active"].disconnect (group_merge_ctrl_toggled);
      sw_tooltips_enabled.notify["active"].disconnect (tooltips_enabled_toggled);
      sw_previews_enabled.notify["active"].disconnect (previews_enabled_toggled);
      adj_preview_delay.value_changed.disconnect (preview_delay_changed);
      adj_preview_size.value_changed.disconnect (preview_size_changed);
      sw_anchor_docklets.notify["active"].disconnect (anchor_docklets_toggled);
      sw_anchor_files.notify["active"].disconnect (anchor_files_toggled);
      sw_pressure_reveal.notify["active"].disconnect (pressure_reveal_toggled);
      sw_zoom_enabled.notify["active"].disconnect (zoom_enabled_toggled);
      cb_alignment.changed.disconnect (alignment_changed);
      cb_items_alignment.changed.disconnect (items_alignment_changed);
    }

    void init_dock_tab () {
      var pos = 0;
      cb_theme.remove_all ();
      foreach (unowned string theme in Plank.Theme.get_theme_list ()) {
        cb_theme.append ("%i".printf (pos), theme);
        if (theme == prefs.Theme)
          cb_theme.set_active (pos);
        pos++;
      }

      cb_hidemode.active_id = ((int) prefs.HideMode).to_string ();
      cb_hidemode.sensitive = (prefs.HideMode != HideType.NONE);
      cb_position.active_id = ((int) prefs.Position).to_string ();
      cb_area_mode.active_id = ((int) prefs.AreaMode).to_string ();
      adj_hide_delay.value = prefs.HideDelay;
      adj_unhide_delay.value = prefs.UnhideDelay;

      refresh_display_plugs ();

      sp_hide_delay.sensitive = (prefs.HideMode != HideType.NONE);
      sp_unhide_delay.sensitive = (prefs.HideMode != HideType.NONE);

      adj_iconsize.value = prefs.IconSize;
      adj_gapsize.value = prefs.GapSize;
      adj_offset.value = prefs.Offset;
      adj_zoom_percent.value = prefs.ZoomPercent;
      s_offset.sensitive = (prefs.Alignment == Gtk.Align.CENTER);
      s_zoom_percent.sensitive = prefs.ZoomEnabled;
      sw_hide.set_active (prefs.HideMode != HideType.NONE);
      sw_primary_display.set_active (prefs.Monitor == "");
      sw_active_display.set_active (prefs.ActiveDisplay);
      adj_active_display_polling_interval.value = prefs.ActiveDisplayPollingInterval;
      if (prefs.ActiveDisplay) {
        cb_display_plug.sensitive = false;
        s_active_display_polling_interval.sensitive = true;
      } else if (prefs.Monitor == "") {
        cb_display_plug.sensitive = false;
        s_active_display_polling_interval.sensitive = false;
      } else {
        cb_display_plug.sensitive = true;
        s_active_display_polling_interval.sensitive = false;
      }
      sw_workspace_only.set_active (prefs.CurrentWorkspaceOnly);
      sw_bring_to_workspace.set_active (prefs.BringToCurrentWorkspace);
      sw_monitor_only.set_active (prefs.RestrictToMonitor);
      sw_show_unpinned.set_active (!prefs.PinnedOnly);
      sw_lock_items.set_active (prefs.LockItems);
      sw_group_merge.set_active (prefs.GroupMerge);
      sw_group_merge_ctrl.set_active (prefs.GroupMergeCtrl);
      sw_group_merge_ctrl.sensitive = prefs.GroupMerge;
      sw_tooltips_enabled.set_active (prefs.TooltipsEnabled);
      sw_previews_enabled.set_active (prefs.PreviewsEnabled);
      adj_preview_delay.value = prefs.PreviewDelay;
      adj_preview_size.value = prefs.PreviewSize;
      sp_preview_delay.sensitive = prefs.PreviewsEnabled;
      sp_preview_size.sensitive = prefs.PreviewsEnabled;
      sw_anchor_docklets.set_active (prefs.AnchorDocklets);
      sw_anchor_files.set_active (prefs.AnchorFiles);
      sw_pressure_reveal.set_active (prefs.PressureReveal);
      sw_zoom_enabled.set_active (prefs.ZoomEnabled);
      cb_alignment.active_id = ((int) prefs.Alignment).to_string ();
      cb_items_alignment.active_id = ((int) prefs.ItemsAlignment).to_string ();
      cb_items_alignment.sensitive = (prefs.Alignment == Gtk.Align.FILL);
    }

    void init_docklets_tab () {
      var model_docklets = new DockletViewModel ();
      var sorted_docklets = new Gtk.TreeModelSort.with_model (model_docklets);

      Gtk.TargetEntry te = { "text/plank-uri-list", Gtk.TargetFlags.SAME_APP, 0 };
      view_docklets.enable_model_drag_source (Gdk.ModifierType.BUTTON1_MASK, { te }, Gdk.DragAction.PRIVATE);
      view_docklets.set_text_column (DockletViewModel.Column.NAME);
      view_docklets.set_tooltip_column (DockletViewModel.Column.DESCRIPTION);
      view_docklets.set_pixbuf_column (DockletViewModel.Column.PIXBUF);
      view_docklets.drag_begin.connect_after (view_drag_begin);
      view_docklets.item_activated.connect (view_item_activated);

      foreach (var docklet in DockletManager.get_default ().list_docklets ()) {
        var pixbuf = DrawingService.load_icon (docklet.get_icon (), 48, 48);
        model_docklets.add (docklet.get_id (), docklet.get_name (), docklet.get_description (), docklet.get_icon (), pixbuf);
      }

      sorted_docklets.set_sort_column_id (DockletViewModel.Column.NAME, Gtk.SortType.ASCENDING);
      view_docklets.set_model (sorted_docklets);
    }

    [CCode (instance_pos = -1)]
    void view_drag_begin (Gtk.Widget widget, Gdk.DragContext context) {
      unowned Gtk.IconView view = (Gtk.IconView) widget;
      var selection = view.get_selected_items ();
      unowned List<Gtk.TreePath>? path_list = selection.first ();
      if (path_list == null)
        return;

      unowned Gtk.TreeModel model = view.get_model ();
      Gtk.TreeIter iter;
      GLib.Value val;
      var path = path_list.data;
      model.get_iter (out iter, path);
      model.get_value (iter, DockletViewModel.Column.ICON, out val);

      var icon_name = val.get_string ();
      var icon_size = prefs.IconSize;
      var window_scale_factor = get_window ().get_scale_factor ();
      icon_size *= window_scale_factor;
      var surface = DrawingService.load_icon_for_scale (icon_name, icon_size, icon_size, window_scale_factor);
      surface.set_device_offset (-icon_size / 2.0, -icon_size / 2.0);
      Gtk.drag_set_icon_surface (context, surface);
    }

    [CCode (instance_pos = -1)]
    void view_item_activated (Gtk.IconView view, Gtk.TreePath path) {
      unowned ApplicationDockItemProvider? provider = (controller.default_provider as ApplicationDockItemProvider);
      if (provider == null)
        return;

      unowned Gtk.TreeModel model = view.get_model ();
      Gtk.TreeIter iter;
      GLib.Value val;
      model.get_iter (out iter, path);
      model.get_value (iter, DockletViewModel.Column.ID, out val);

      var uri = "%s%s".printf (DOCKLET_URI_PREFIX, val.get_string ());
      debug ("Try to add docklet for '%s'", uri);
      provider.add_item_with_uri (uri);
    }
  }
}
