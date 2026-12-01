import { isNuiMessage } from '../useNuiEvent';
import React, { useState, useEffect, useRef } from 'react';

interface Report {
  id: number;
  playerName: string;
  playerId: number;
  reporterName: string;
  reporterId: number;
  reason: string;
  message: string;
  timestamp: string;
  status: 'open' | 'claimed' | 'closed';
  claimedBy?: string;
  messages?: ChatMessage[];
}

interface ChatMessage {
  id: number;
  sender: string;
  senderId: number;
  message: string;
  timestamp: string;
  type: 'player' | 'staff' | 'system';
}

interface StaffChatMessage {
  id: number;
  sender: string;
  senderId: number;
  message: string;
  timestamp: string;
}

const Reports: React.FC = () => {
  const [reports, setReports] = useState<Report[]>([]);
  const [selectedReport, setSelectedReport] = useState<Report | null>(null);
  const [chatMessages, setChatMessages] = useState<ChatMessage[]>([]);
  const [staffChatMessages, setStaffChatMessages] = useState<StaffChatMessage[]>([]);
  const [newMessage, setNewMessage] = useState('');
  const [staffMessage, setStaffMessage] = useState('');
  const [activeTab, setActiveTab] = useState<'reports' | 'staff'>('reports');
  const chatEndRef = useRef<HTMLDivElement>(null);
  const staffChatEndRef = useRef<HTMLDivElement>(null);

  const normalizeChatMessage = (raw: any): ChatMessage => {
    const rawType = raw?.type ?? raw?.senderType;
    const normalizedType: ChatMessage['type'] =
      rawType === 'staff' || rawType === 'admin'
        ? 'staff'
        : rawType === 'system'
        ? 'system'
        : 'player';

    return {
      id: Number(raw?.id ?? Date.now()),
      sender: typeof raw?.sender === 'string' && raw.sender !== '' ? raw.sender : 'System',
      senderId: Number(raw?.senderId ?? 0),
      message: typeof raw?.message === 'string' ? raw.message : '',
      timestamp: typeof raw?.timestamp === 'string' ? raw.timestamp : new Date(Number(raw?.timestamp || 0) * 1000).toISOString(),
      type: normalizedType,
    };
  };

  const normalizeReport = (raw: any): Report => {
    const reportMessages = Array.isArray(raw?.messages) ? raw.messages.map(normalizeChatMessage) : [];
    const latestMessage = reportMessages.length > 0
      ? reportMessages[reportMessages.length - 1].message
      : (typeof raw?.message === 'string' ? raw.message : '');

    const rawStatus = raw?.status;
    const status: Report['status'] =
      rawStatus === 'claimed' || rawStatus === 'closed'
        ? rawStatus
        : 'open';

    return {
      id: Number(raw?.id ?? raw?.reporterId ?? raw?.playerId ?? 0),
      playerName: typeof raw?.playerName === 'string' && raw.playerName !== '' ? raw.playerName : 'Unknown',
      playerId: Number(raw?.playerId ?? raw?.reporterId ?? raw?.id ?? 0),
      reporterName: typeof raw?.reporterName === 'string' && raw.reporterName !== '' ? raw.reporterName : 'Unknown',
      reporterId: Number(raw?.reporterId ?? raw?.playerId ?? raw?.id ?? 0),
      reason: typeof raw?.reason === 'string' ? raw.reason : latestMessage,
      message: latestMessage,
      timestamp: typeof raw?.timestamp === 'string' ? raw.timestamp : new Date().toISOString(),
      status,
      claimedBy: typeof raw?.claimedBy === 'string' ? raw.claimedBy : undefined,
      messages: reportMessages,
    };
  };

  const normalizeStaffChatMessage = (raw: any): StaffChatMessage => ({
    id: Number(raw?.id ?? Date.now()),
    sender: typeof raw?.sender === 'string' && raw.sender !== '' ? raw.sender : 'Staff',
    senderId: Number(raw?.senderId ?? 0),
    message: typeof raw?.message === 'string' ? raw.message : '',
    timestamp: typeof raw?.timestamp === 'string' ? raw.timestamp : new Date().toISOString(),
  });

  const fetchReports = () => {
    fetch('https://peleg-admin/getAdminReports', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({}),
    })
      .then((resp) => resp.json())
      .then((data) => {
        if (data?.status !== 'ok') return;
        const incomingReports = Array.isArray(data.reports) ? data.reports.map(normalizeReport) : [];
        const incomingStaffChat = Array.isArray(data.staffChatMessages)
          ? data.staffChatMessages.map(normalizeStaffChatMessage)
          : [];
        setReports(incomingReports);
        setStaffChatMessages(incomingStaffChat);
      })
      .catch(() => {
        setReports([]);
        setStaffChatMessages([]);
      });
  };

  useEffect(() => {
    fetchReports();
  }, []);

  // Listen for NUI messages
  useEffect(() => {
    const handleMessage = (event: MessageEvent) => {
      if (!isNuiMessage(event)) return;
      const data = event.data;
      
      if (data.action === 'updateReports' && data.reports) {
        setReports(Array.isArray(data.reports) ? data.reports.map(normalizeReport) : []);
      }
      
      if (data.action === 'reportChanged') {
        setReports(previous => {
          const others = previous.filter(report => report.id !== data.reportId);
          if (!data.report || !data.message) return others;
          const update = normalizeReport(data.report);
          const message = normalizeChatMessage(data.message);
          const current = previous.find(report => report.id === data.reportId);
          const retained = (current?.messages || []).filter(entry =>
            entry.id >= data.firstMessageId && entry.id < message.id);
          update.messages = [...retained, message];
          return [...others, update].sort((left, right) => right.timestamp.localeCompare(left.timestamp));
        });
      }
      
      if (data.action === 'staffChatMessage') {
        setStaffChatMessages(prev => [...prev, normalizeStaffChatMessage(data)]);
      }

      if (data.action === 'staffChatHistory' && Array.isArray(data.messages)) {
        setStaffChatMessages(data.messages.map(normalizeStaffChatMessage));
      }
    };

    window.addEventListener('message', handleMessage);
    return () => window.removeEventListener('message', handleMessage);
  }, [selectedReport]);

  // Auto-scroll chat
  useEffect(() => {
    chatEndRef.current?.scrollIntoView({ behavior: 'smooth' });
  }, [chatMessages]);

  useEffect(() => {
    staffChatEndRef.current?.scrollIntoView({ behavior: 'smooth' });
  }, [staffChatMessages]);

  useEffect(() => {
    if (!selectedReport) return;
    const updatedReport = reports.find((report) => report.id === selectedReport.id);
    if (!updatedReport) {
      setSelectedReport(null);
      setChatMessages([]);
      return;
    }
    setSelectedReport(updatedReport);
    setChatMessages(updatedReport.messages || []);
  }, [reports, selectedReport]);

  const formatTime = (isoString: string) => {
    const date = new Date(isoString);
    return date.toLocaleTimeString('en-US', { hour: '2-digit', minute: '2-digit' });
  };

  const formatTimeAgo = (isoString: string) => {
    const seconds = Math.floor((Date.now() - new Date(isoString).getTime()) / 1000);
    if (seconds < 60) return `${seconds}s ago`;
    const minutes = Math.floor(seconds / 60);
    if (minutes < 60) return `${minutes}m ago`;
    return `${Math.floor(minutes / 60)}h ago`;
  };

  const handleClaimReport = (reportId: number) => {
    fetch('https://peleg-admin/claimReport', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ reportId }),
    })
      .then((resp) => resp.json())
      .then((data) => {
        if (data?.status === 'ok') {
          fetchReports();
        }
      })
      .catch(console.error);
  };

  const handleCloseReport = (reportId: number) => {
    fetch('https://peleg-admin/closeReport', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ reportId }),
    })
      .then((resp) => resp.json())
      .then((data) => {
        if (data?.status === 'ok') {
          fetchReports();
          if (selectedReport?.id === reportId) {
            setSelectedReport(null);
            setChatMessages([]);
          }
        }
      })
      .catch(console.error);
  };

  const handleSendMessage = () => {
    if (!newMessage.trim() || !selectedReport) return;
    
    fetch('https://peleg-admin/sendReportMessage', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ reportId: selectedReport.id, message: newMessage }),
    })
      .then((resp) => resp.json())
      .then((data) => {
        if (data?.status === 'ok') {
          setNewMessage('');
        }
      })
      .catch(console.error);
  };

  const handleSendStaffMessage = () => {
    if (!staffMessage.trim()) return;
    
    fetch('https://peleg-admin/sendStaffChatMessage', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ message: staffMessage }),
    })
      .then((resp) => resp.json())
      .then((data) => {
        if (data?.status === 'ok') {
          setStaffMessage('');
        }
      })
      .catch(console.error);
  };

  const handleGoToPlayer = (playerId: number) => {
    fetch('https://peleg-admin/spectatePlayer', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ playerId }),
    }).catch(console.error);
  };

  const openReports = reports.filter(r => r.status === 'open');
  const claimedReports = reports.filter(r => r.status === 'claimed');
  const closedReports = reports.filter(r => r.status === 'closed');

  return (
    <div className="h-full flex flex-col">
      {/* Header */}
      <div className="flex items-center justify-between mb-4">
        <h1 className="text-2xl font-bold text-white">Reports</h1>
        <div className="flex items-center gap-4">
          <div className="flex items-center gap-2 text-sm">
            <span className="px-2 py-1 rounded bg-emerald-500/20 text-emerald-400">{openReports.length} Open</span>
            <span className="px-2 py-1 rounded bg-amber-500/20 text-amber-400">{claimedReports.length} Claimed</span>
            <span className="px-2 py-1 rounded bg-[#252a32] text-[#6b7280]">{closedReports.length} Closed</span>
          </div>
        </div>
      </div>

      {/* Main Content */}
      <div className="flex-1 flex gap-4 min-h-0">
        {/* Left Panel - Reports List */}
        <div className="w-80 flex flex-col">
          <div className="flex gap-2 mb-3">
            <button
              onClick={() => setActiveTab('reports')}
              className={`flex-1 px-3 py-2 rounded text-sm font-medium transition-colors ${
                activeTab === 'reports' ? 'bg-white text-black' : 'bg-[#252a32] text-[#9ca3af] hover:text-white'
              }`}
            >
              Reports ({openReports.length + claimedReports.length})
            </button>
            <button
              onClick={() => setActiveTab('staff')}
              className={`flex-1 px-3 py-2 rounded text-sm font-medium transition-colors ${
                activeTab === 'staff' ? 'bg-white text-black' : 'bg-[#252a32] text-[#9ca3af] hover:text-white'
              }`}
            >
              Staff Chat
            </button>
          </div>

          {activeTab === 'reports' ? (
            <div className="flex-1 bg-[#1e2128] rounded border border-[#2f333d] overflow-hidden flex flex-col">
              <div className="flex-1 overflow-y-auto custom-scrollbar p-2 space-y-2">
                {/* Open Reports */}
                {openReports.length > 0 && (
                  <>
                    <div className="text-xs text-[#6b7280] uppercase px-2 py-1">Open Reports</div>
                    {openReports.map(report => (
                      <div
                        key={report.id}
                        onClick={() => {
                          setSelectedReport(report);
                          setChatMessages(report.messages || []);
                        }}
                        className={`p-3 rounded border cursor-pointer transition-colors ${
                          selectedReport?.id === report.id
                            ? 'bg-white/10 border-white/30'
                            : 'bg-[#16181e] border-[#2f333d] hover:border-[#3a4049]'
                        }`}
                      >
                        <div className="flex items-center justify-between mb-1">
                          <span className="text-sm font-medium text-white">{report.playerName}</span>
                          <span className="text-xs text-[#6b7280]">{formatTimeAgo(report.timestamp)}</span>
                        </div>
                        <div className="text-xs text-emerald-400 mb-1">{report.reason}</div>
                        <div className="text-xs text-[#6b7280] truncate">Reported by {report.reporterName}</div>
                      </div>
                    ))}
                  </>
                )}

                {/* Claimed Reports */}
                {claimedReports.length > 0 && (
                  <>
                    <div className="text-xs text-[#6b7280] uppercase px-2 py-1 mt-2">Claimed</div>
                    {claimedReports.map(report => (
                      <div
                        key={report.id}
                        onClick={() => {
                          setSelectedReport(report);
                          setChatMessages(report.messages || []);
                        }}
                        className={`p-3 rounded border cursor-pointer transition-colors ${
                          selectedReport?.id === report.id
                            ? 'bg-white/10 border-white/30'
                            : 'bg-[#16181e] border-[#2f333d] hover:border-[#3a4049]'
                        }`}
                      >
                        <div className="flex items-center justify-between mb-1">
                          <span className="text-sm font-medium text-white">{report.playerName}</span>
                          <span className="text-xs text-amber-400">{report.claimedBy}</span>
                        </div>
                        <div className="text-xs text-[#9ca3af] truncate">{report.reason}</div>
                      </div>
                    ))}
                  </>
                )}

                {openReports.length === 0 && claimedReports.length === 0 && (
                  <div className="text-center py-8 text-[#6b7280]">
                    <i className="fas fa-check-circle text-3xl mb-2"></i>
                    <p className="text-sm">No active reports</p>
                  </div>
                )}
              </div>
            </div>
          ) : (
            <div className="flex-1 bg-[#1e2128] rounded border border-[#2f333d] overflow-hidden flex flex-col">
              {/* Staff Chat */}
              <div className="flex-1 overflow-y-auto custom-scrollbar p-3 space-y-3">
                {staffChatMessages.map(msg => (
                  <div key={msg.id} className={`flex flex-col ${msg.senderId === 0 ? 'items-end' : 'items-start'}`}>
                    <div className={`max-w-[85%] px-3 py-2 rounded-lg ${
                      msg.senderId === 0 
                        ? 'bg-white text-black' 
                        : 'bg-[#252a32] text-white'
                    }`}>
                      <div className="text-xs font-medium mb-0.5 text-[#6b7280]">{msg.sender}</div>
                      <div className="text-sm">{msg.message}</div>
                    </div>
                    <span className="text-[10px] text-[#6b7280] mt-0.5">{formatTime(msg.timestamp)}</span>
                  </div>
                ))}
                <div ref={staffChatEndRef} />
              </div>
              
              {/* Staff Chat Input */}
              <div className="p-3 border-t border-[#2f333d]">
                <div className="flex gap-2">
                  <input
                    type="text"
                    value={staffMessage}
                    onChange={(e) => setStaffMessage(e.target.value)}
                    onKeyDown={(e) => e.key === 'Enter' && handleSendStaffMessage()}
                    placeholder="Message staff..."
                    className="flex-1 px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
                  />
                  <button
                    onClick={handleSendStaffMessage}
                    className="px-3 py-2 bg-white hover:bg-gray-200 text-black rounded transition-colors"
                  >
                    <i className="fas fa-paper-plane"></i>
                  </button>
                </div>
              </div>
            </div>
          )}
        </div>

        {/* Right Panel - Chat or Report Details */}
        <div className="flex-1 bg-[#1e2128] rounded border border-[#2f333d] overflow-hidden flex flex-col">
          {selectedReport ? (
            <>
              {/* Report Header */}
              <div className="p-4 border-b border-[#2f333d] bg-[#16181e]">
                <div className="flex items-center justify-between">
                  <div className="flex items-center gap-3">
                    <div className="w-10 h-10 rounded bg-[#252a32] flex items-center justify-center text-white font-bold">
                      {selectedReport.playerName.substring(0, 2).toUpperCase()}
                    </div>
                    <div>
                      <h3 className="text-white font-medium">{selectedReport.playerName}</h3>
                      <div className="text-xs text-[#6b7280]">ID: {selectedReport.playerId}</div>
                    </div>
                  </div>
                  <div className="flex items-center gap-2">
                    {selectedReport.status === 'open' && (
                      <button
                        onClick={() => handleClaimReport(selectedReport.id)}
                        className="px-3 py-1.5 bg-white hover:bg-gray-200 text-black rounded text-sm transition-colors"
                      >
                        Claim
                      </button>
                    )}
                    <button
                      onClick={() => handleGoToPlayer(selectedReport.playerId)}
                      className="px-3 py-1.5 bg-[#252a32] hover:bg-[#2f333d] text-white rounded text-sm transition-colors"
                    >
                      Spectate
                    </button>
                    <button
                      onClick={() => handleCloseReport(selectedReport.id)}
                      className="px-3 py-1.5 bg-rose-500/20 hover:bg-rose-500/30 text-rose-400 rounded text-sm transition-colors"
                    >
                      Close
                    </button>
                  </div>
                </div>
                
                <div className="mt-3 p-3 bg-[#252a32] rounded border border-[#2f333d]">
                  <div className="flex items-center justify-between mb-1">
                    <span className="text-xs text-emerald-400">{selectedReport.reason}</span>
                    <span className="text-xs text-[#6b7280]">{formatTimeAgo(selectedReport.timestamp)}</span>
                  </div>
                  <p className="text-sm text-white">{selectedReport.message}</p>
                  <div className="mt-2 text-xs text-[#6b7280]">
                    Reported by <span className="text-[#9ca3af]">{selectedReport.reporterName}</span> (ID: {selectedReport.reporterId})
                  </div>
                </div>
              </div>

              {/* Chat Messages */}
              <div className="flex-1 overflow-y-auto custom-scrollbar p-4 space-y-4">
                {/* System Message */}
                <div className="flex justify-center">
                  <span className="px-3 py-1 rounded-full bg-[#252a32] text-xs text-[#6b7280]">
                    Report opened - Chat started
                  </span>
                </div>
                
                {chatMessages.map(msg => (
                  <div key={msg.id} className={`flex ${msg.type === 'staff' ? 'justify-end' : 'justify-start'}`}>
                    <div className={`max-w-[70%] px-4 py-2 rounded-lg ${
                      msg.type === 'staff' 
                        ? 'bg-white text-black' 
                        : msg.type === 'system'
                        ? 'bg-[#252a32] text-[#9ca3af] text-center w-full max-w-full'
                        : 'bg-[#252a32] text-white'
                    }`}>
                      {msg.type !== 'staff' && msg.type !== 'system' && (
                        <div className="text-xs text-emerald-400 mb-0.5">{msg.sender}</div>
                      )}
                      <div className="text-sm">{msg.message}</div>
                      <div className={`text-[10px] mt-1 ${msg.type === 'staff' ? 'text-[#6b7280]' : 'text-[#6b7280]'}`}>
                        {formatTime(msg.timestamp)}
                      </div>
                    </div>
                  </div>
                ))}
                <div ref={chatEndRef} />
              </div>

              {/* Chat Input */}
              <div className="p-4 border-t border-[#2f333d] bg-[#16181e]">
                <div className="flex gap-3">
                  <input
                    type="text"
                    value={newMessage}
                    onChange={(e) => setNewMessage(e.target.value)}
                    onKeyDown={(e) => e.key === 'Enter' && handleSendMessage()}
                    placeholder="Type a message to the player..."
                    className="flex-1 px-4 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
                  />
                  <button
                    onClick={handleSendMessage}
                    disabled={!newMessage.trim()}
                    className="px-4 py-2 bg-white hover:bg-gray-200 disabled:bg-[#252a32] disabled:text-[#6b7280] text-black rounded transition-colors"
                  >
                    <i className="fas fa-paper-plane"></i>
                  </button>
                </div>
              </div>
            </>
          ) : (
            <div className="flex-1 flex items-center justify-center text-[#6b7280]">
              <div className="text-center">
                <i className="fas fa-comments text-4xl mb-3"></i>
                <p>Select a report to view chat</p>
              </div>
            </div>
          )}
        </div>
      </div>
    </div>
  );
};

export default Reports;
