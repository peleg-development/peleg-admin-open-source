import React, { useMemo } from 'react';
import { UITheme } from '../../types/ui';

interface ComserveHudProps {
  isOpen: boolean;
  remaining: number;
  total: number;
  reason: string;
  admin: string;
  assignedAt: number;
  applyClothing: boolean;
  theme?: UITheme;
}

const ComserveHud: React.FC<ComserveHudProps> = ({
  isOpen,
  remaining,
  total,
  reason,
  admin,
  assignedAt,
  applyClothing,
  theme = 'default'
}) => {
  const progress = useMemo(() => {
    if (total <= 0) return 0;
    const completed = Math.max(0, total - remaining);
    return Math.min(100, Math.round((completed / total) * 100));
  }, [remaining, total]);

  const formattedAssignedAt = useMemo(() => {
    if (!assignedAt) return 'Unknown';
    return new Date(assignedAt * 1000).toLocaleString();
  }, [assignedAt]);

  if (!isOpen) return null;

  return (
    <div className={`theme-scope theme-${theme} fixed bottom-6 right-6 z-[55] pointer-events-none`}>
      <div className="w-[360px] overflow-hidden rounded-2xl border border-[#252830] bg-[#14161c]/95 shadow-[0_24px_70px_rgba(0,0,0,0.45)]">
        <div className="border-b border-[#252830] bg-[linear-gradient(135deg,rgba(34,211,238,0.14),rgba(20,22,28,0.05))] px-4 py-3">
          <div className="flex items-center justify-between gap-3">
            <div>
              <div className="text-[15px] font-semibold tracking-wide text-white">Comserve</div>
              <div className="mt-1 text-[11px] uppercase tracking-[0.24em] text-[#6b7280]">Active Assignment</div>
            </div>
            <div className="flex items-center gap-2">
              {applyClothing && (
                <span className="rounded-full border border-cyan-500/30 bg-cyan-500/10 px-2 py-1 text-[10px] font-semibold uppercase tracking-[0.18em] text-cyan-300">
                  Uniform
                </span>
              )}
              <span className="rounded-full border border-emerald-500/30 bg-emerald-500/10 px-2 py-1 text-[10px] font-semibold uppercase tracking-[0.18em] text-emerald-300">
                Active
              </span>
            </div>
          </div>
        </div>

        <div className="space-y-3 px-4 py-4">
          <div className="grid grid-cols-2 gap-3">
            <div className="rounded-xl border border-[#252830] bg-[#1a1d24] p-3">
              <div className="text-[10px] uppercase tracking-[0.18em] text-[#6b7280]">Remaining</div>
              <div className="mt-2 text-[28px] font-semibold leading-none text-cyan-300">{remaining}</div>
            </div>
            <div className="rounded-xl border border-[#252830] bg-[#1a1d24] p-3">
              <div className="text-[10px] uppercase tracking-[0.18em] text-[#6b7280]">Total</div>
              <div className="mt-2 text-[28px] font-semibold leading-none text-white">{total}</div>
            </div>
          </div>

          <div className="rounded-xl border border-[#252830] bg-[#1a1d24] p-3">
            <div className="mb-2 flex items-center justify-between text-[10px] uppercase tracking-[0.18em] text-[#6b7280]">
              <span>Progress</span>
              <span>{progress}%</span>
            </div>
            <div className="h-2 overflow-hidden rounded-full bg-[#0f1115]">
              <div
                className="h-full rounded-full bg-[linear-gradient(90deg,#06b6d4,#22c55e)] transition-all duration-300"
                style={{ width: `${progress}%` }}
              />
            </div>
          </div>

          <div className="rounded-xl border border-[#252830] bg-[#1a1d24] p-3">
            <div className="text-[10px] uppercase tracking-[0.18em] text-[#6b7280]">Reason</div>
            <div className="mt-2 text-[13px] leading-5 text-white break-words">{reason || 'No reason provided'}</div>
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div className="rounded-xl border border-[#252830] bg-[#1a1d24] p-3">
              <div className="text-[10px] uppercase tracking-[0.18em] text-[#6b7280]">Staff</div>
              <div className="mt-2 text-[13px] font-medium text-white">{admin || 'Unknown'}</div>
            </div>
            <div className="rounded-xl border border-[#252830] bg-[#1a1d24] p-3">
              <div className="text-[10px] uppercase tracking-[0.18em] text-[#6b7280]">Assigned</div>
              <div className="mt-2 text-[13px] font-medium text-white">{formattedAssignedAt}</div>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
};

export default ComserveHud;
