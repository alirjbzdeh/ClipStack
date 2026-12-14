// ClipStack for GNOME: a tiny clipboard history in the top bar.
// Copyright (c) 2026 alirjbzdeh. See LICENSE for terms.

import GObject from 'gi://GObject';
import St from 'gi://St';
import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import GdkPixbuf from 'gi://GdkPixbuf';
import Cogl from 'gi://Cogl';
import Meta from 'gi://Meta';
import Shell from 'gi://Shell';

import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import * as PopupMenu from 'resource:///org/gnome/shell/ui/popupMenu.js';
import * as Config from 'resource:///org/gnome/shell/misc/config.js';
import {ensureActorVisibleInScrollView} from 'resource:///org/gnome/shell/misc/animationUtils.js';

const SHELL_MAJOR = parseInt(Config.PACKAGE_VERSION.split('.')[0], 10);

const MAX_ITEMS = 50;
const MAX_IMAGE_BYTES = 20 * 1024 * 1024; // skip giant images to keep memory sane
const PREVIEW_LINES = 3;
const PREVIEW_LINE_CHARS = 60;
const THUMB_MAX_WIDTH = 260;
const THUMB_MAX_HEIGHT = 80;

// Password managers (KeePassXC, Bitwarden, etc.) mark secrets with this type.
const SECRET_MIMETYPES = ['x-kde-passwordManagerHint'];
const IMAGE_MIMETYPE = 'image/png';
const FILE_MIMETYPES = ['text/uri-list', 'x-special/gnome-copied-files'];

const CLIPBOARD = St.ClipboardType.CLIPBOARD;

/// Watches the clipboard and keeps a capped, de-duplicated history (in memory only).
class ClipboardStore {
    constructor(onChange) {
        this.items = []; // {id, kind: 'text'|'image', text?, bytes?}
        this._nextId = 1;
        this._onChange = onChange;
        this._clipboard = St.Clipboard.get_default();
        this._selection = global.display.get_selection();
        this._ownerChangedId = this._selection.connect('owner-changed', (_sel, type) => {
            if (type === Meta.SelectionType.SELECTION_CLIPBOARD)
                this._capture();
        });
        this._capture(); // seed with whatever is on the clipboard now
    }

    destroy() {
        if (this._ownerChangedId) {
            this._selection.disconnect(this._ownerChangedId);
            this._ownerChangedId = 0;
        }
        this.items = [];
        this._onChange = null;
    }

    _capture() {
        const types = this._selection.get_mimetypes(Meta.SelectionType.SELECTION_CLIPBOARD) ?? [];
        if (types.some(t => SECRET_MIMETYPES.includes(t)))
            return;

        // Prefer images when the clipboard holds image data that isn't a copied file.
        const isFile = types.some(t => FILE_MIMETYPES.includes(t));
        if (!isFile && types.includes(IMAGE_MIMETYPE)) {
            this._clipboard.get_content(CLIPBOARD, IMAGE_MIMETYPE, (_clip, bytes) => {
                const size = bytes?.get_size() ?? 0;
                if (size === 0 || size > MAX_IMAGE_BYTES)
                    return;
                // St frees these bytes after the callback, so keep our own copy.
                this._add({kind: 'image', bytes: new GLib.Bytes(bytes.toArray())});
            });
            return;
        }

        this._clipboard.get_text(CLIPBOARD, (_clip, text) => {
            if (text && text.trim().length > 0)
                this._add({kind: 'text', text});
        });
    }

    _same(a, b) {
        if (a.kind !== b.kind)
            return false;
        if (a.kind === 'text')
            return a.text === b.text;
        return a.bytes.get_size() === b.bytes.get_size() && a.bytes.equal(b.bytes);
    }

    _add(content) {
        if (!this._onChange)
            return; // destroyed while a read was in flight
        this.items = this.items.filter(i => !this._same(i, content)); // move duplicates to the top
        this.items.unshift({...content, id: this._nextId++});
        if (this.items.length > MAX_ITEMS)
            this.items.length = MAX_ITEMS;
        this._onChange();
    }

    /// Put an item back on the clipboard and move it to the top.
    copy(item) {
        if (item.kind === 'text')
            this._clipboard.set_text(CLIPBOARD, item.text);
        else
            this._clipboard.set_content(CLIPBOARD, IMAGE_MIMETYPE, item.bytes);
        this.items = [item, ...this.items.filter(i => i.id !== item.id)];
        this._onChange?.();
    }

    delete(item) {
        this.items = this.items.filter(i => i.id !== item.id);
        this._onChange?.();
    }

    clear() {
        this.items = [];
        this._onChange?.();
    }
}

function previewText(text) {
    const lines = text.trim().split('\n');
    const shown = lines.slice(0, PREVIEW_LINES).map(line => {
        line = line.replace(/\t/g, '    ').trimEnd();
        return line.length > PREVIEW_LINE_CHARS ? `${line.slice(0, PREVIEW_LINE_CHARS)}…` : line;
    });
    if (lines.length > PREVIEW_LINES)
        shown[shown.length - 1] += ' …';
    return shown.join('\n');
}

/// A small preview that keeps the image's aspect ratio (decoded once per item).
function imageThumbnail(item) {
    const holder = new St.Bin({x_expand: true, x_align: Clutter.ActorAlign.START});
    try {
        if (!item.thumb) {
            const stream = Gio.MemoryInputStream.new_from_bytes(item.bytes);
            item.thumb = GdkPixbuf.Pixbuf.new_from_stream_at_scale(
                stream, THUMB_MAX_WIDTH, THUMB_MAX_HEIGHT, true, null);
        }
        const pb = item.thumb;
        const format = pb.has_alpha ? Cogl.PixelFormat.RGBA_8888 : Cogl.PixelFormat.RGB_888;
        const content = St.ImageContent.new_with_preferred_size(pb.width, pb.height);
        const pixels = pb.read_pixel_bytes();
        if (SHELL_MAJOR >= 47) {
            // GNOME 47+ wants the Cogl context first.
            const ctx = Clutter.get_default_backend().get_cogl_context();
            content.set_bytes(ctx, pixels, format, pb.width, pb.height, pb.rowstride);
        } else {
            content.set_bytes(pixels, format, pb.width, pb.height, pb.rowstride);
        }
        holder.set_child(new St.Widget({content, width: pb.width, height: pb.height}));
    } catch (e) {
        holder.set_child(new St.Label({text: '[image]', style_class: 'clipstack-dim'}));
        console.warn(`ClipStack: could not preview image: ${e.message}`);
    }
    return holder;
}

const ClipRow = GObject.registerClass(
class ClipRow extends PopupMenu.PopupBaseMenuItem {
    _init(item, index, {onPick, onDelete, onMove}) {
        super._init({style_class: 'clipstack-row'});
        this._item = item;
        this._index = index;
        this._onDelete = onDelete;
        this._onMove = onMove;

        this.add_child(new St.Label({
            text: index < 9 ? `${index + 1}` : ' ',
            style_class: 'clipstack-index',
            y_align: Clutter.ActorAlign.START,
        }));

        if (item.kind === 'text') {
            const label = new St.Label({
                text: previewText(item.text),
                style_class: 'clipstack-text',
                x_expand: true,
                y_align: Clutter.ActorAlign.CENTER,
            });
            label.clutter_text.line_wrap = false;
            this.add_child(label);
        } else {
            this.add_child(imageThumbnail(item));
        }

        const del = new St.Button({
            style_class: 'clipstack-delete',
            child: new St.Icon({icon_name: 'window-close-symbolic', icon_size: 14}),
            can_focus: false,
            y_align: Clutter.ActorAlign.CENTER,
            accessible_name: 'Delete',
        });
        del.connect('clicked', () => onDelete(item));
        this.add_child(del);

        this.connect('activate', () => onPick(item));
    }

    vfunc_key_press_event(event) {
        const key = event.get_key_symbol();
        if (key === Clutter.KEY_Delete || key === Clutter.KEY_KP_Delete || key === Clutter.KEY_BackSpace) {
            this._onDelete(this._item);
            return Clutter.EVENT_STOP;
        }
        // Move one row at a time and stop at the ends (no wrap-around).
        if (key === Clutter.KEY_Up || key === Clutter.KEY_KP_Up) {
            this._onMove(this._index - 1);
            return Clutter.EVENT_STOP;
        }
        if (key === Clutter.KEY_Down || key === Clutter.KEY_KP_Down) {
            this._onMove(this._index + 1);
            return Clutter.EVENT_STOP;
        }
        return super.vfunc_key_press_event(event);
    }
});

const Indicator = GObject.registerClass(
class Indicator extends PanelMenu.Button {
    _init(shortcutLabel) {
        super._init(0.0, 'ClipStack');
        this._shortcutLabel = shortcutLabel;
        this._rows = [];

        this.add_child(new St.Icon({
            icon_name: 'edit-paste-symbolic',
            style_class: 'system-status-icon',
        }));
        this.menu.actor.add_style_class_name('clipstack-menu');

        this.store = new ClipboardStore(() => {
            if (this.menu.isOpen)
                this._rebuild();
        });

        this._buildMenu();

        this.menu.connect('open-state-changed', (_menu, open) => {
            if (!open)
                return;
            this._rebuild();
            // The menu takes key focus right after opening; select the newest item after that.
            this._clearFocusIdle();
            this._focusIdleId = GLib.idle_add(GLib.PRIORITY_DEFAULT, () => {
                this._focusIdleId = 0;
                this._focusRow(0);
                return GLib.SOURCE_REMOVE;
            });
        });

        // 1–9 quick pick while the menu is open.
        this.menu.actor.connect('key-press-event', (_actor, event) => {
            const key = event.get_key_symbol();
            let n = -1;
            if (key >= Clutter.KEY_1 && key <= Clutter.KEY_9)
                n = key - Clutter.KEY_1;
            else if (key >= Clutter.KEY_KP_1 && key <= Clutter.KEY_KP_9)
                n = key - Clutter.KEY_KP_1;
            if (n >= 0 && n < this.store.items.length) {
                this._pick(this.store.items[n]);
                return Clutter.EVENT_STOP;
            }
            return Clutter.EVENT_PROPAGATE;
        });
    }

    _buildMenu() {
        // Header: title, shortcut hint and Clear.
        const header = new PopupMenu.PopupBaseMenuItem({reactive: false, can_focus: false});
        const box = new St.BoxLayout({style_class: 'clipstack-header', x_expand: true});
        box.add_child(new St.Label({
            text: 'Clipboard',
            style_class: 'clipstack-title',
            x_expand: true,
            y_align: Clutter.ActorAlign.CENTER,
        }));
        box.add_child(new St.Label({
            text: this._shortcutLabel,
            style_class: 'clipstack-dim',
            y_align: Clutter.ActorAlign.CENTER,
        }));
        this._clearButton = new St.Button({
            label: 'Clear',
            style_class: 'clipstack-clear button',
            can_focus: false,
        });
        this._clearButton.connect('clicked', () => this.store.clear());
        box.add_child(this._clearButton);
        header.add_child(box);
        this.menu.addMenuItem(header);
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());

        // Scrollable list of history items.
        this._listSection = new PopupMenu.PopupMenuSection();
        this._scroll = new St.ScrollView({
            style_class: 'clipstack-scroll',
            overlay_scrollbars: true,
            hscrollbar_policy: St.PolicyType.NEVER,
            vscrollbar_policy: St.PolicyType.AUTOMATIC,
        });
        this._scroll.add_child(this._listSection.actor);
        const scrollSection = new PopupMenu.PopupMenuSection();
        scrollSection.actor.add_child(this._scroll);
        this.menu.addMenuItem(scrollSection);

        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());
        const footer = new PopupMenu.PopupBaseMenuItem({reactive: false, can_focus: false});
        footer.add_child(new St.Label({
            text: '↑↓ select · Enter copy · 1–9 quick pick · Del remove',
            style_class: 'clipstack-dim',
        }));
        this.menu.addMenuItem(footer);
    }

    _rebuild() {
        const focused = global.stage.get_key_focus();
        const focusIndex = this._rows.findIndex(r => r === focused);

        this._listSection.removeAll();
        this._rows = [];
        const items = this.store.items;
        this._clearButton.reactive = items.length > 0;

        if (items.length === 0) {
            const empty = new PopupMenu.PopupBaseMenuItem({
                reactive: false,
                can_focus: false,
                style_class: 'clipstack-empty',
            });
            empty.add_child(new St.Label({
                text: 'Copy something to get started',
                style_class: 'clipstack-dim',
                x_expand: true,
                x_align: Clutter.ActorAlign.CENTER,
            }));
            this._listSection.addMenuItem(empty);
            if (focusIndex >= 0)
                this.menu.actor.grab_key_focus();
            return;
        }

        items.forEach((item, index) => {
            const row = new ClipRow(item, index, {
                onPick: it => this._pick(it),
                onDelete: it => this.store.delete(it),
                onMove: i => this._focusRow(Math.max(0, Math.min(i, this._rows.length - 1))),
            });
            row.connect('key-focus-in', () => ensureActorVisibleInScrollView(this._scroll, row));
            this._listSection.addMenuItem(row);
            this._rows.push(row);
        });

        // Keep keyboard focus near where it was (e.g. after deleting a row).
        if (focusIndex >= 0)
            this._focusRow(Math.min(focusIndex, this._rows.length - 1));
    }

    _focusRow(index) {
        const row = this._rows[index];
        if (row)
            row.grab_key_focus();
    }

    _pick(item) {
        this.store.copy(item);
        this.menu.close();
    }

    _clearFocusIdle() {
        if (this._focusIdleId) {
            GLib.source_remove(this._focusIdleId);
            this._focusIdleId = 0;
        }
    }

    destroy() {
        this._clearFocusIdle();
        this.store?.destroy();
        this.store = null;
        super.destroy();
    }
});

// Turn '<Super><Shift>v' into 'Super+Shift+V' for the header hint.
function shortcutLabel(accel) {
    if (!accel)
        return '';
    const mods = [...accel.matchAll(/<([^>]+)>/g)].map(m => {
        const name = m[1].toLowerCase();
        if (name === 'primary' || name === 'control' || name === 'ctrl')
            return 'Ctrl';
        if (name === 'mod1' || name === 'alt')
            return 'Alt';
        return m[1][0].toUpperCase() + m[1].slice(1).toLowerCase();
    });
    const key = accel.replace(/<[^>]+>/g, '');
    return [...mods, key.length === 1 ? key.toUpperCase() : key].join('+');
}

export default class ClipStackExtension extends Extension {
    enable() {
        this._settings = this.getSettings();
        const accel = this._settings.get_strv('toggle-menu')[0];
        this._indicator = new Indicator(shortcutLabel(accel));
        Main.panel.addToStatusArea(this.uuid, this._indicator);

        Main.wm.addKeybinding(
            'toggle-menu',
            this._settings,
            Meta.KeyBindingFlags.IGNORE_AUTOREPEAT,
            Shell.ActionMode.NORMAL | Shell.ActionMode.OVERVIEW,
            () => this._indicator?.menu.toggle()
        );
    }

    disable() {
        // History lives in memory only, so it is cleared here (log out, screen lock, disable).
        Main.wm.removeKeybinding('toggle-menu');
        this._indicator?.destroy();
        this._indicator = null;
        this._settings = null;
    }
}
