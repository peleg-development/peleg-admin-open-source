import React, { useEffect, useMemo, useRef, useState } from 'react';

export interface ReportChatMessage {
  id: number | string;
  sender: string;
  senderType?: 'player' | 'admin' | 'system';
  message: string;
  timestamp: number;
}

interface ReportChatProps {
  isOpen: boolean;
  hasActiveReport: boolean;
  reporterName: string;
  messages: ReportChatMessage[];
  onSend: (message: string) => void;
  onClose: () => void;
}

const ReportChat: React.FC<ReportChatProps> = ({
  isOpen,
  hasActiveReport,
  reporterName,
  messages,
  onSend,
  onClose
}) => {
  const [newMessage, setNewMessage] = useState('');
  const listRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (!isOpen) {
      setNewMessage('');
    }
  }, [isOpen]);

  useEffect(() => {
    if (!isOpen || !listRef.current) return;
    listRef.current.scrollTop = listRef.current.scrollHeight;
  }, [isOpen, messages]);

  const statusText = useMemo(() => {
    return hasActiveReport ? 'Report Active' : 'Start New Report';
  }, [hasActiveReport]);

  const handleSend = () => {
    const trimmed = newMessage.trim();
    if (!trimmed) return;
    onSend(trimmed);
    setNewMessage('');
  };

  if (!isOpen) return null;

  return (
    <div className="fixed inset-0 z-[80] bg-black/70 flex items-center justify-center">
      <div className="w-[92vw] max-w-[520px] h-[78vh] max-h-[680px] bg-[#1a1d24] border border-[#2f333d] rounded-lg shadow-2xl overflow-hidden flex flex-col">
        <div className="px-4 py-3 border-b border-[#2f333d] bg-[#16181e] flex items-center justify-between">
          <div className="flex items-center gap-3">
            <div className="w-8 h-8 rounded bg-[#252a32] flex items-center justify-center">
              <i className="fa-solid fa-flag text-[#9ca3af] text-sm"></i>
            </div>
            <div>
              <div className="text-sm font-semibold text-white">Report Chat</div>
              <div className="text-xs text-[#9ca3af]">
                {reporterName ? `${reporterName} - ${statusText}` : statusText}
              </div>
            </div>
          </div>
          <button
            onClick={onClose}
            className="w-7 h-7 rounded flex items-center justify-center text-[#6b7280] hover:text-white hover:bg-[#2a2e36] transition-colors"
          >
            <i className="fa-solid fa-xmark"></i>
          </button>
        </div>

        <div ref={listRef} className="flex-1 overflow-y-auto p-4 space-y-3 bg-[#1a1d24]">
          {messages.length === 0 ? (
            <div className="h-full flex items-center justify-center">
              <div className="text-center">
                <i className="fa-solid fa-comments text-2xl text-[#3a4049] mb-2"></i>
                <p className="text-sm text-[#9ca3af]">Write your report details to contact staff.</p>
              </div>
            </div>
          ) : (
            messages.map((message) => {
              const isAdmin = message.senderType === 'admin';
              const isSystem = message.senderType === 'system';
              const bubbleClass = isSystem
                ? 'bg-[#252a32] border-[#3a4049] text-[#e5e7eb]'
                : isAdmin
                  ? 'bg-[#1f2a3a] border-[#334155] text-[#dbeafe]'
                  : 'bg-[#252a32] border-[#2f333d] text-white';

              return (
                <div key={`${message.id}-${message.timestamp}`} className={`rounded border px-3 py-2 ${bubbleClass}`}>
                  <div className="flex items-center justify-between mb-1">
                    <span className="text-xs font-medium">{message.sender || 'System'}</span>
                    <span className="text-[10px] text-[#9ca3af]">
                      {new Date((message.timestamp || 0) * 1000).toLocaleTimeString()}
                    </span>
                  </div>
                  <div className="text-sm whitespace-pre-wrap break-words">{message.message}</div>
                </div>
              );
            })
          )}
        </div>

        <div className="p-3 border-t border-[#2f333d] bg-[#16181e]">
          <div className="flex items-center gap-2">
            <input
              type="text"
              value={newMessage}
              onChange={(e) => setNewMessage(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === 'Enter') {
                  e.preventDefault();
                  handleSend();
                }
              }}
              placeholder="Type your report message..."
              className="flex-1 h-10 px-3 bg-[#252a32] border border-[#2f333d] rounded text-sm text-white placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
            />
            <button
              onClick={handleSend}
              disabled={!newMessage.trim()}
              className="h-10 px-4 bg-white hover:bg-gray-200 disabled:opacity-50 disabled:cursor-not-allowed text-black rounded text-sm font-medium transition-colors"
            >
              Send
            </button>
          </div>
        </div>
      </div>
    </div>
  );
};

export default ReportChat;
