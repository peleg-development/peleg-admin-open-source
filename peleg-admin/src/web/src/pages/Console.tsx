import { isNuiMessage } from '../useNuiEvent';
import React, { useState, useEffect, useRef } from 'react';
import { useNavigate } from 'react-router-dom';
import CustomSelect, { SelectOption } from '../components/ui/CustomSelect';

interface ConsoleMessage {
  id: number;
  timestamp: string;
  type: 'info' | 'warning' | 'error' | 'success' | 'command' | 'resource' | 'player' | 'death' | 'explosion' | 'server';
  message: string;
  source?: string;
  playerId?: number;
  playerName?: string;
  playerIdentifier?: string;
}

const filterOptions: SelectOption[] = [
  { value: 'all', label: 'All Messages', icon: 'fas fa-layer-group' },
  { value: 'info', label: 'Info', icon: 'fas fa-info-circle' },
  { value: 'warning', label: 'Warnings', icon: 'fas fa-exclamation-triangle' },
  { value: 'error', label: 'Errors', icon: 'fas fa-times-circle' },
  { value: 'success', label: 'Success', icon: 'fas fa-check-circle' },
  { value: 'command', label: 'Commands', icon: 'fas fa-terminal' },
  { value: 'resource', label: 'Resources', icon: 'fas fa-cube' },
  { value: 'player', label: 'Players', icon: 'fas fa-user' },
  { value: 'death', label: 'Deaths', icon: 'fas fa-skull' },
  { value: 'explosion', label: 'Explosions', icon: 'fas fa-bomb' },
  { value: 'server', label: 'Server', icon: 'fas fa-server' },
];

const quickCommands = ['restart peleg-admin', 'stop peleg-admin', 'status', 'list', 'resources', 'help'];

const escapeRegExp = (value: string) => value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

const Console: React.FC = () => {
  const navigate = useNavigate();
  const [messages, setMessages] = useState<ConsoleMessage[]>([]);
  const [command, setCommand] = useState('');
  const [commandHistory, setCommandHistory] = useState<string[]>([]);
  const [historyIndex, setHistoryIndex] = useState(-1);
  const [isConnected] = useState(true);
  const [autoScroll] = useState(true);
  const [filter, setFilter] = useState<string>('all');
  
  const consoleRef = useRef<HTMLDivElement>(null);
  const inputRef = useRef<HTMLInputElement>(null);

  // Listen for real-time console messages
  useEffect(() => {
    const handleMessage = (event: MessageEvent) => {
      if (!isNuiMessage(event)) return;
      if (event.data.type === 'consoleMessage') {
        const newMessage: ConsoleMessage = {
          id: Date.now() + Math.random(),
          timestamp: new Date().toLocaleTimeString(),
          type: event.data.messageType || 'info',
          message: event.data.message,
          source: event.data.source || 'server',
          playerId: event.data.playerId,
          playerName: event.data.playerName,
          playerIdentifier: event.data.playerIdentifier
        };
        setMessages(prev => [...prev.slice(-999), newMessage]);
      }
    };

    window.addEventListener('message', handleMessage);
    
    fetch('https://peleg-admin/getConsoleMessages', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({})
    })
    .then(response => response.json())
    .then(data => {
      if (data.messages) setMessages(data.messages);
    })
    .catch(() => {
      setMessages([{
        id: 1,
        timestamp: new Date().toLocaleTimeString(),
        type: 'success',
        message: 'Console initialized',
        source: 'system'
      }]);
    });

    return () => window.removeEventListener('message', handleMessage);
  }, []);

  // Auto-scroll to bottom
  useEffect(() => {
    if (autoScroll && consoleRef.current) {
      consoleRef.current.scrollTop = consoleRef.current.scrollHeight;
    }
  }, [messages, autoScroll]);

  // Focus input on mount
  useEffect(() => {
    inputRef.current?.focus();
  }, []);

  const handleCommandSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    if (!command.trim()) return;

    const newHistory = [command, ...commandHistory.filter(cmd => cmd !== command)].slice(0, 50);
    setCommandHistory(newHistory);
    setHistoryIndex(-1);

    const commandMessage: ConsoleMessage = {
      id: Date.now(),
      timestamp: new Date().toLocaleTimeString(),
      type: 'command',
      message: `> ${command}`,
      source: 'user'
    };
    setMessages(prev => [...prev, commandMessage]);

    fetch('https://peleg-admin/executeConsoleCommand', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ command })
    })
    .then(response => response.json())
    .then(data => {
      if (data.success) {
        const responseMessage: ConsoleMessage = {
          id: Date.now() + 1,
          timestamp: new Date().toLocaleTimeString(),
          type: data.error ? 'error' : 'success',
          message: data.message || `Command executed: ${command}`,
          source: 'server'
        };
        setMessages(prev => [...prev, responseMessage]);
      }
    })
    .catch(() => {
      setMessages(prev => [...prev, {
        id: Date.now() + 1,
        timestamp: new Date().toLocaleTimeString(),
        type: 'error',
        message: `Failed to execute command: ${command}`,
        source: 'system'
      }]);
    });

    setCommand('');
  };

  const handleKeyDown = (e: React.KeyboardEvent) => {
    if (e.key === 'ArrowUp') {
      e.preventDefault();
      if (historyIndex < commandHistory.length - 1) {
        const newIndex = historyIndex + 1;
        setHistoryIndex(newIndex);
        setCommand(commandHistory[newIndex]);
      }
    } else if (e.key === 'ArrowDown') {
      e.preventDefault();
      if (historyIndex > 0) {
        const newIndex = historyIndex - 1;
        setHistoryIndex(newIndex);
        setCommand(commandHistory[newIndex]);
      } else if (historyIndex === 0) {
        setHistoryIndex(-1);
        setCommand('');
      }
    }
  };

  const clearConsole = () => setMessages([]);

  const getMessageTypeColor = (type: string) => {
    switch (type) {
      case 'error': return 'text-rose-400';
      case 'warning': return 'text-amber-400';
      case 'success': return 'text-emerald-400';
      case 'command': return 'text-blue-400';
      case 'player': return 'text-indigo-400';
      case 'death': return 'text-rose-500';
      case 'explosion': return 'text-orange-400';
      case 'resource': return 'text-cyan-400';
      case 'server': return 'text-[#9ca3af]';
      default: return 'text-white';
    }
  };

  const getMessageTypeIcon = (type: string) => {
    switch (type) {
      case 'error': return 'fa-times-circle';
      case 'warning': return 'fa-exclamation-triangle';
      case 'success': return 'fa-check-circle';
      case 'command': return 'fa-terminal';
      case 'resource': return 'fa-cube';
      case 'player': return 'fa-user';
      case 'death': return 'fa-skull';
      case 'explosion': return 'fa-bomb';
      case 'server': return 'fa-server';
      default: return 'fa-info-circle';
    }
  };

  const handlePlayerClick = (playerId?: number, playerName?: string, playerIdentifier?: string) => {
    if (playerId || playerIdentifier) {
      const searchTerm = playerName || playerIdentifier || playerId?.toString();
      navigate('/players', { state: { searchTerm } });
    }
  };

  const renderMessage = (message: ConsoleMessage) => {
    const { message: text, playerId, playerName, playerIdentifier } = message;
    
    if (playerId || playerName || playerIdentifier) {
      const displayName = playerName || `Player ${playerId}` || playerIdentifier;
      const highlightTargets = [displayName, playerId?.toString(), playerIdentifier]
        .filter((target): target is string => typeof target === 'string' && target.trim() !== '')
        .filter((target, index, targets) => targets.findIndex(entry => entry.toLowerCase() === target.toLowerCase()) === index)
        .sort((left, right) => right.length - left.length);

      if (highlightTargets.length === 0) {
        return <span>{text}</span>;
      }

      const parts = text.split(new RegExp(`(${highlightTargets.map(escapeRegExp).join('|')})`, 'gi'));
      
      return (
        <span>
          {parts.map((part, index) => {
            const isPlayerRef = highlightTargets.some(target => part.toLowerCase() === target.toLowerCase());
            
            return isPlayerRef ? (
              <button
                key={index}
                onClick={() => handlePlayerClick(playerId, playerName, playerIdentifier)}
                className="text-blue-400 hover:text-blue-300 underline cursor-pointer bg-transparent border-none p-0"
              >
                {part}
              </button>
            ) : (
              <span key={index}>{part}</span>
            );
          })}
        </span>
      );
    }
    
    return <span>{text}</span>;
  };

  const filteredMessages = filter === 'all' 
    ? messages 
    : messages.filter(msg => msg.type === filter);

  return (
    <div className="h-full flex flex-col">
      {/* Header */}
      <div className="flex items-center justify-between mb-4">
        <div className="flex items-center gap-4">
          <h1 className="text-2xl font-bold text-white">Console</h1>
          <div className="flex items-center gap-2">
            <div className={`w-2 h-2 rounded-full ${isConnected ? 'bg-emerald-500 animate-pulse' : 'bg-rose-500'}`}></div>
            <span className="text-xs text-[#9ca3af]">{isConnected ? 'Connected' : 'Disconnected'}</span>
          </div>
        </div>

        <div className="flex items-center gap-2">
          <CustomSelect
            options={filterOptions}
            value={filter}
            onChange={setFilter}
            size="sm"
            className="w-40"
          />
          <button
            onClick={clearConsole}
            className="px-3 py-2 bg-[#252a32] hover:bg-[#2f333d] text-[#9ca3af] hover:text-white rounded transition-colors text-sm border border-[#2f333d]"
          >
            <i className="fas fa-trash-alt mr-1.5"></i>
            Clear
          </button>
        </div>
      </div>

      {/* Console Output */}
      <div 
        ref={consoleRef}
        className="flex-1 bg-[#16181e] rounded border border-[#2f333d] overflow-y-auto p-4 font-mono text-sm min-h-0"
      >
        {filteredMessages.length === 0 ? (
          <div className="flex flex-col items-center justify-center h-full text-[#6b7280]">
            <i className="fas fa-terminal text-3xl mb-3"></i>
            <p>No messages to display</p>
            <p className="text-xs mt-1">Try changing the filter or execute a command</p>
          </div>
        ) : (
          <div className="space-y-1">
            {filteredMessages.map((message) => (
              <div
                key={message.id}
                className="flex items-start gap-3 py-1.5 px-2 hover:bg-[#252a32]/30 rounded transition-colors group"
              >
                <span className="text-xs text-[#6b7280] shrink-0 w-14">{message.timestamp}</span>
                <div className="shrink-0 w-5 text-center pt-0.5">
                  <i className={`fas ${getMessageTypeIcon(message.type)} ${getMessageTypeColor(message.type)} text-xs`}></i>
                </div>
                <div className="flex-1 min-w-0">
                  <span className={`${getMessageTypeColor(message.type)} text-sm break-words`}>
                    {renderMessage(message)}
                  </span>
                  {message.source && message.source !== 'server' && (
                    <span className="text-xs text-[#6b7280] ml-2">[{message.source}]</span>
                  )}
                </div>
              </div>
            ))}
          </div>
        )}
      </div>

      {/* Command Input */}
      <div className="mt-4 bg-[#1e2128] rounded border border-[#2f333d] p-4">
        <form onSubmit={handleCommandSubmit} className="flex items-center gap-3">
          <div className="flex-1 relative">
            <input
              ref={inputRef}
              type="text"
              value={command}
              onChange={(e) => setCommand(e.target.value)}
              onKeyDown={handleKeyDown}
              placeholder="Enter server command..."
              disabled={!isConnected}
              className="w-full px-4 py-2.5 bg-[#252a32] border border-[#2f333d] rounded text-white placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049] font-mono text-sm"
            />
            {commandHistory.length > 0 && (
              <div className="absolute right-3 top-1/2 transform -translate-y-1/2 text-xs text-[#6b7280]">
                ↑↓ history
              </div>
            )}
          </div>
          <button
            type="submit"
            disabled={!command.trim() || !isConnected}
            className="px-5 py-2.5 bg-white hover:bg-gray-200 disabled:bg-[#252a32] disabled:text-[#6b7280] disabled:cursor-not-allowed text-black rounded transition-colors text-sm font-medium"
          >
            <i className="fas fa-paper-plane mr-2"></i>
            Execute
          </button>
        </form>
        
        {/* Quick Commands */}
        <div className="mt-3 flex flex-wrap items-center gap-2">
          <span className="text-xs text-[#6b7280]">Quick:</span>
          {quickCommands.map((cmd) => (
            <button
              key={cmd}
              onClick={() => setCommand(cmd)}
              className="px-2 py-1 text-xs bg-[#252a32] hover:bg-[#2f333d] text-[#9ca3af] hover:text-white rounded transition-colors border border-[#2f333d]"
            >
              {cmd}
            </button>
          ))}
        </div>
      </div>
    </div>
  );
};

export default Console;
