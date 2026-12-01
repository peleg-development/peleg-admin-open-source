import { useEffect, useMemo, useRef, useState } from 'react';
import SearchBar from '../ui/SearchBar';
import { AdminProfile, UITheme, UI_THEME_OPTIONS } from '../../types/ui';

interface TopbarProps {
  setSidebarOpen: (open: boolean) => void;
  theme?: UITheme;
  onThemeChange?: (theme: UITheme) => void;
  adminProfile?: AdminProfile | null;
  localeCode?: string;
  availableLocales?: string[];
  onLocaleChange?: (locale: string) => void;
}

const Topbar = ({
  setSidebarOpen,
  theme = 'default',
  onThemeChange,
  adminProfile,
  localeCode = 'en',
  availableLocales = ['en'],
  onLocaleChange
}: TopbarProps) => {
  const [profileOpen, setProfileOpen] = useState(false);
  const [languageMenuOpen, setLanguageMenuOpen] = useState(false);
  const [settingsOpen, setSettingsOpen] = useState(false);
  const [avatarLoadFailed, setAvatarLoadFailed] = useState(false);
  const [newPassword, setNewPassword] = useState('');
  const [confirmPassword, setConfirmPassword] = useState('');
  const [saveStatus, setSaveStatus] = useState<{ type: 'success' | 'error'; text: string } | null>(null);
  const [isSaving, setIsSaving] = useState(false);
  const profileRef = useRef<HTMLDivElement>(null);
  const languageMenuRef = useRef<HTMLDivElement>(null);

  const safeUsername = useMemo(() => {
    const raw = (adminProfile?.username || '').trim();
    if (!raw) return '';
    if (/^(license|steam|discord|xbl|live|fivem|ip):/i.test(raw)) return '';
    return raw;
  }, [adminProfile?.username]);

  const displayName = useMemo(
    () => adminProfile?.discordUsername || adminProfile?.displayName || safeUsername || 'Admin',
    [adminProfile?.discordUsername, adminProfile?.displayName, safeUsername]
  );

  const secondaryText = useMemo(() => {
    if (adminProfile?.group) return adminProfile.group;
    if (adminProfile?.discordId) return `Discord - ${adminProfile.discordId}`;
    return 'Staff';
  }, [adminProfile]);

  const avatarLetter = (displayName.trim().charAt(0) || 'A').toUpperCase();
  const fallbackDiscordAvatar = useMemo(() => {
    const discordId = adminProfile?.discordId?.trim();
    if (!discordId) return null;

    try {
      const numericId = Number.parseInt(discordId, 10);
      if (!Number.isFinite(numericId)) {
        return 'https://cdn.discordapp.com/embed/avatars/0.png';
      }
      const index = Math.floor(numericId / 4194304) % 6;
      return `https://cdn.discordapp.com/embed/avatars/${index}.png`;
    } catch {
      return 'https://cdn.discordapp.com/embed/avatars/0.png';
    }
  }, [adminProfile?.discordId]);

  const avatarUrl = adminProfile?.discordAvatar || fallbackDiscordAvatar;

  useEffect(() => {
    setAvatarLoadFailed(false);
  }, [avatarUrl]);

  useEffect(() => {
    const onClickOutside = (event: MouseEvent) => {
      const target = event.target as Node;
      if (profileRef.current && !profileRef.current.contains(target)) {
        setProfileOpen(false);
      }
      if (languageMenuRef.current && !languageMenuRef.current.contains(target)) {
        setLanguageMenuOpen(false);
      }
    };

    if (profileOpen || languageMenuOpen) {
      document.addEventListener('mousedown', onClickOutside);
    }

    return () => document.removeEventListener('mousedown', onClickOutside);
  }, [profileOpen, languageMenuOpen]);

  const closeSettings = () => {
    setSettingsOpen(false);
    setNewPassword('');
    setConfirmPassword('');
    setSaveStatus(null);
    setIsSaving(false);
  };

  const updatePassword = async () => {
    const trimmedPassword = newPassword.trim();
    const trimmedConfirm = confirmPassword.trim();

    if (!trimmedPassword) {
      setSaveStatus({ type: 'error', text: 'Password cannot be empty.' });
      return;
    }

    if (trimmedPassword.length < 4) {
      setSaveStatus({ type: 'error', text: 'Password must be at least 4 characters.' });
      return;
    }

    if (trimmedPassword !== trimmedConfirm) {
      setSaveStatus({ type: 'error', text: 'Passwords do not match.' });
      return;
    }

    setIsSaving(true);
    setSaveStatus(null);

    try {
      const response = await fetch('https://peleg-admin/updateMyAdminCredentials', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({ password: trimmedPassword })
      });
      const payload = await response.json();

      if (payload?.status === 'ok') {
        setSaveStatus({ type: 'success', text: payload.message || 'Password updated.' });
        setNewPassword('');
        setConfirmPassword('');
      } else {
        setSaveStatus({ type: 'error', text: payload?.message || 'Failed to update password.' });
      }
    } catch {
      setSaveStatus({ type: 'error', text: 'Failed to update password.' });
    } finally {
      setIsSaving(false);
    }
  };

  return (
    <>
      <header className="h-14 px-4 flex items-center justify-between bg-[#16181e] border-b border-[#252830]">
        <div className="flex items-center gap-3">
          <button
            onClick={() => setSidebarOpen(true)}
            className="lg:hidden p-2 -ml-2 text-[#6b7280] hover:text-[#d1d5db] transition-colors"
          >
            <i className="fa-solid fa-bars text-sm" />
          </button>

          <SearchBar
            placeholder="Search..."
            className="w-64 hidden sm:block"
          />
        </div>

        <div className="flex items-center gap-1">
          <div className="relative" ref={languageMenuRef}>
            <button
              onClick={() => {
                setProfileOpen(false);
                setLanguageMenuOpen((prev) => !prev);
              }}
              className="h-8 px-2 flex items-center gap-1 rounded border border-transparent text-[#6b7280] hover:text-white hover:bg-[#252a32] transition-colors"
              title="Language"
            >
              <i className="fa-solid fa-language text-sm" />
              <span className="hidden md:block text-[11px] font-semibold tracking-wide">{localeCode.toUpperCase()}</span>
            </button>

            {languageMenuOpen && (
              <div className="absolute right-0 top-full mt-1 w-36 border border-[#2f333d] bg-[#16181d] shadow-xl overflow-hidden z-[75]">
                <div className="px-3 py-2 border-b border-[#23262d] text-[11px] text-[#6b7280] uppercase tracking-wide">
                  Language
                </div>
                <div className="max-h-48 overflow-y-auto language-menu-scrollbar">
                  {availableLocales.map((locale) => {
                    const isSelected = locale === localeCode;
                    return (
                      <button
                        key={locale}
                        onClick={() => {
                          onLocaleChange?.(locale);
                        }}
                        className={`w-full px-3 py-2 text-left text-[13px] transition-colors ${
                          isSelected
                            ? 'text-white bg-[#252a32]'
                            : 'text-[#9ca3af] hover:text-white hover:bg-[#1f2229]'
                        }`}
                      >
                        {locale.toUpperCase()}
                      </button>
                    );
                  })}
                </div>
              </div>
            )}
          </div>

          <div className="relative" ref={profileRef}>
            <button
              onClick={() => setProfileOpen((prev) => !prev)}
              className="flex items-center gap-2 p-1.5 rounded border border-transparent text-[#9ca3af] hover:text-white hover:bg-[#252a32] transition-colors"
            >
              <div className="w-7 h-7 rounded overflow-hidden bg-[#2f333d] flex items-center justify-center">
                {avatarUrl && !avatarLoadFailed ? (
                  <img
                    src={avatarUrl}
                    alt={displayName}
                    className="w-full h-full object-cover"
                    onError={() => setAvatarLoadFailed(true)}
                  />
                ) : adminProfile?.discordId ? (
                  <i className="fa-brands fa-discord text-[12px] text-indigo-300" />
                ) : (
                  <span className="text-xs font-medium text-white">{avatarLetter}</span>
                )}
              </div>
              <span className="hidden md:block text-[13px] text-[#d1d5db] max-w-[160px] truncate">{displayName}</span>
              <i className="fa-solid fa-chevron-down text-[10px] text-[#6b7280] hidden md:block" />
            </button>

            {profileOpen && (
              <div className="absolute right-0 top-full mt-1 w-56 border border-[#2f333d] bg-[#16181d] shadow-xl overflow-hidden z-[75]">
                <div className="px-3 py-3 border-b border-[#23262d]">
                  <div className="text-[13px] text-white truncate">{displayName}</div>
                  <div className="text-[11px] text-[#6b7280] truncate">{secondaryText}</div>
                </div>
                <button
                  onClick={() => {
                    setProfileOpen(false);
                    setSettingsOpen(true);
                  }}
                  className="w-full px-3 py-2 text-left text-[13px] text-[#9ca3af] hover:text-white hover:bg-[#1f2229] transition-colors"
                >
                  <i className="fa-solid fa-gear w-4 text-center mr-2" />
                  Settings
                </button>
                <button
                  onClick={() => {
                    setProfileOpen(false);
                    fetch('https://peleg-admin/close', {
                      method: 'POST',
                      headers: { 'Content-Type': 'application/json' },
                      body: JSON.stringify({})
                    });
                  }}
                  className="w-full px-3 py-2 text-left text-[13px] text-rose-400 hover:bg-[#1f2229] transition-colors"
                >
                  <i className="fa-solid fa-right-from-bracket w-4 text-center mr-2" />
                  Close Panel
                </button>
              </div>
            )}
          </div>
        </div>
      </header>

      {settingsOpen && (
        <div
          className="fixed inset-0 z-[90] bg-black/70 flex items-center justify-center p-4"
          data-modal="true"
          data-open={settingsOpen.toString()}
          onClick={closeSettings}
        >
          <div
            className="w-full max-w-xl rounded-lg border border-[#2f333d] bg-[#1a1d24] overflow-hidden"
            onClick={(event) => event.stopPropagation()}
          >
            <div className="px-4 py-3 border-b border-[#2f333d] bg-[#16181e] flex items-center justify-between">
              <div>
                <h3 className="text-sm font-semibold text-white">Settings</h3>
                <p className="text-xs text-[#6b7280]">Theme and account security</p>
              </div>
              <button
                onClick={closeSettings}
                className="w-7 h-7 rounded flex items-center justify-center text-[#6b7280] hover:text-white hover:bg-[#2a2e36] transition-colors"
              >
                <i className="fa-solid fa-xmark" />
              </button>
            </div>

            <div className="p-4 space-y-5">
              <section>
                <h4 className="text-sm text-white font-medium mb-2">Theme</h4>
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                  {UI_THEME_OPTIONS.map((option) => {
                    const selected = theme === option.value;
                    return (
                      <button
                        key={option.value}
                        onClick={() => onThemeChange?.(option.value)}
                        className={`text-left rounded border px-3 py-2 transition-colors ${
                          selected
                            ? 'bg-white/10 border-white/40 text-white'
                            : 'bg-[#252a32] border-[#2f333d] text-[#9ca3af] hover:text-white hover:border-[#3a4049]'
                        }`}
                      >
                        <div className="text-sm font-medium flex items-center gap-2">
                          <i className={`fa-solid ${option.icon}`} />
                          {option.label}
                        </div>
                        <div className="text-[11px] mt-1 opacity-80">{option.description}</div>
                      </button>
                    );
                  })}
                </div>
              </section>

              <section>
                <h4 className="text-sm text-white font-medium mb-2">Change Password</h4>
                <div className="space-y-2">
                  <input
                    type="password"
                    placeholder="New password"
                    value={newPassword}
                    onChange={(event) => setNewPassword(event.target.value)}
                    className="w-full px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
                  />
                  <input
                    type="password"
                    placeholder="Confirm password"
                    value={confirmPassword}
                    onChange={(event) => setConfirmPassword(event.target.value)}
                    className="w-full px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
                  />
                </div>

                {saveStatus && (
                  <div className={`mt-2 text-xs ${
                    saveStatus.type === 'success' ? 'text-emerald-400' : 'text-rose-400'
                  }`}>
                    {saveStatus.text}
                  </div>
                )}

                <div className="flex justify-end mt-3">
                  <button
                    onClick={updatePassword}
                    disabled={isSaving}
                    className="px-4 py-2 rounded bg-white/10 hover:bg-white/20 border border-white/20 text-white text-sm font-medium disabled:opacity-60 disabled:cursor-not-allowed transition-colors"
                  >
                    {isSaving ? 'Saving...' : 'Update Password'}
                  </button>
                </div>
              </section>
            </div>
          </div>
        </div>
      )}
    </>
  );
};

export default Topbar;
