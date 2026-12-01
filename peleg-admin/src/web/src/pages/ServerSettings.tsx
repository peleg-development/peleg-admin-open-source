import { useState, useEffect } from 'react';
import { 
  ServerIcon,
  ChartBarIcon,
  ShieldCheckIcon,
  ClockIcon,
  ChatBubbleLeftRightIcon,
  CloudIcon,
  DocumentTextIcon,
  ArrowPathIcon,
  CheckCircleIcon,
} from '@heroicons/react/24/outline';

interface ServerSetting {
  name: string;
  value: string | number | boolean;
  type: 'text' | 'number' | 'boolean' | 'select';
  description: string;
  options?: string[];
  category: string;
  requiresRestart: boolean;
}

const ServerSettings = () => {
  const [settings, setSettings] = useState<ServerSetting[]>([]);
  const [filteredSettings, setFilteredSettings] = useState<ServerSetting[]>([]);
  const [searchTerm, setSearchTerm] = useState('');
  const [activeCategory, setActiveCategory] = useState('all');
  const [isLoading, setIsLoading] = useState(true);
  const [hasChanges, setHasChanges] = useState(false);
  const [restartRequired, setRestartRequired] = useState(false);
  const [saveSuccess, setSaveSuccess] = useState(false);
  
  // Mock categories for UI organization
  const categories = [
    { id: 'all', name: 'All Settings', icon: ServerIcon },
    { id: 'performance', name: 'Performance', icon: ChartBarIcon },
    { id: 'security', name: 'Security', icon: ShieldCheckIcon },
    { id: 'gameplay', name: 'Gameplay', icon: ClockIcon },
    { id: 'chat', name: 'Chat & Communication', icon: ChatBubbleLeftRightIcon },
    { id: 'weather', name: 'Weather & Time', icon: CloudIcon },
    { id: 'logs', name: 'Logging', icon: DocumentTextIcon },
  ];
  
  // Generate mock data for development
  useEffect(() => {
    const mockSettings: ServerSetting[] = [
      {
        name: 'server_name',
        value: 'My FiveM Server',
        type: 'text',
        description: 'The name of your server as displayed in the server browser',
        category: 'performance',
        requiresRestart: true
      },
      {
        name: 'max_players',
        value: 64,
        type: 'number',
        description: 'Maximum number of players allowed on the server',
        category: 'performance',
        requiresRestart: true
      },
      {
        name: 'enable_anticheat',
        value: true,
        type: 'boolean',
        description: 'Enable advanced anti-cheat protection',
        category: 'security',
        requiresRestart: true
      },
      {
        name: 'log_level',
        value: 'info',
        type: 'select',
        options: ['error', 'warn', 'info', 'debug', 'verbose'],
        description: 'Level of detail for server logs',
        category: 'logs',
        requiresRestart: false
      },
      {
        name: 'enable_pvp',
        value: true,
        type: 'boolean',
        description: 'Allow player vs player combat',
        category: 'gameplay',
        requiresRestart: false
      },
      {
        name: 'voice_enabled',
        value: true,
        type: 'boolean',
        description: 'Enable in-game voice chat',
        category: 'chat',
        requiresRestart: true
      },
      {
        name: 'voice_range',
        value: 50,
        type: 'number',
        description: 'Default voice chat range in meters',
        category: 'chat',
        requiresRestart: false
      },
      {
        name: 'weather_sync',
        value: 'dynamic',
        type: 'select',
        options: ['static', 'dynamic', 'realistic', 'disabled'],
        description: 'Weather synchronization mode',
        category: 'weather',
        requiresRestart: false
      },
      {
        name: 'chat_proximity',
        value: true,
        type: 'boolean',
        description: 'Enable proximity-based chat',
        category: 'chat',
        requiresRestart: false
      },
      {
        name: 'chat_filter',
        value: true,
        type: 'boolean',
        description: 'Enable chat filter for profanity',
        category: 'chat',
        requiresRestart: false
      },
      {
        name: 'time_scale',
        value: 1,
        type: 'number',
        description: 'Speed of time passage (1 = real time)',
        category: 'weather',
        requiresRestart: false
      },
      {
        name: 'server_logo',
        value: 'https://example.com/logo.png',
        type: 'text',
        description: 'URL to your server logo',
        category: 'performance',
        requiresRestart: false
      },
      {
        name: 'log_retention_days',
        value: 7,
        type: 'number',
        description: 'Number of days to keep logs before automatic deletion',
        category: 'logs',
        requiresRestart: false
      },
      {
        name: 'max_ping',
        value: 300,
        type: 'number',
        description: 'Maximum ping before player is kicked (ms)',
        category: 'security',
        requiresRestart: false
      },
      {
        name: 'enable_whitelist',
        value: false,
        type: 'boolean',
        description: 'Enable server whitelist',
        category: 'security',
        requiresRestart: false
      }
    ];
    
    setIsLoading(false);
    setSettings(mockSettings);
    setFilteredSettings(mockSettings);
  }, []);
  
  // Filter settings based on search and category
  useEffect(() => {
    let filtered = [...settings];
    
    // Filter by search term
    if (searchTerm) {
      filtered = filtered.filter(setting => 
        setting.name.toLowerCase().includes(searchTerm.toLowerCase()) ||
        setting.description.toLowerCase().includes(searchTerm.toLowerCase())
      );
    }
    
    // Filter by category
    if (activeCategory !== 'all') {
      filtered = filtered.filter(setting => setting.category === activeCategory);
    }
    
    setFilteredSettings(filtered);
  }, [settings, searchTerm, activeCategory]);
  
  // Handle setting changes
  const handleSettingChange = (name: string, value: string | number | boolean) => {
    const updatedSettings = settings.map(setting => {
      if (setting.name === name) {
        // Convert value based on setting type
        let processedValue = value;
        if (setting.type === 'number' && typeof value === 'string') {
          processedValue = Number(value);
        }
        
        // Check if restart required for this setting
        if (setting.requiresRestart && setting.value !== processedValue) {
          setRestartRequired(true);
        }
        
        return { ...setting, value: processedValue };
      }
      return setting;
    });
    
    setSettings(updatedSettings);
    setHasChanges(true);
  };
  
  // Save settings
  const saveSettings = () => {
    // In a real implementation, this would send a message to your Lua backend
    // console.log('Saving settings:', settings);
    
    // Simulate success message
    setSaveSuccess(true);
    setTimeout(() => setSaveSuccess(false), 3000);
    setHasChanges(false);
  };
  
  // Restart server
  const restartServer = () => {
    if (window.confirm('Are you sure you want to restart the server? All players will be disconnected.')) {
      // In a real implementation, this would send a message to your Lua backend
      // console.log('Restarting server...');
    }
  };
  
  return (
    <div className="space-y-6">
      <div className="flex justify-between items-center">
        <h1 className="text-2xl font-bold text-secondary-100">Server Settings</h1>
        <div className="flex items-center space-x-2">
          <div className="relative">
            <input
              type="text"
              className="input-field pl-3 h-9 w-64"
              placeholder="Search settings..."
              value={searchTerm}
              onChange={(e) => setSearchTerm(e.target.value)}
            />
          </div>
        </div>
      </div>
      
      {/* Categories */}
      <div className="bg-secondary-800 rounded-lg p-1 flex flex-wrap gap-1">
        {categories.map((category) => (
          <button
            key={category.id}
            className={`px-3 py-2 rounded-md text-sm font-medium transition flex items-center ${
              activeCategory === category.id 
                ? 'bg-primary-600 text-white' 
                : 'text-secondary-300 hover:bg-secondary-700 hover:text-secondary-100'
            }`}
            onClick={() => setActiveCategory(category.id)}
          >
            <category.icon className="w-4 h-4 mr-1.5" />
            {category.name}
          </button>
        ))}
      </div>
      
      {isLoading ? (
        <div className="flex justify-center py-8">
          <div className="animate-spin rounded-full h-8 w-8 border-t-2 border-b-2 border-primary-500"></div>
        </div>
      ) : (
        <>
          {/* Settings List */}
          <div className="bg-secondary-800 rounded-lg border border-secondary-700 divide-y divide-secondary-700">
            {filteredSettings.length > 0 ? (
              filteredSettings.map((setting) => (
                <div key={setting.name} className="p-4">
                  <div className="flex flex-col md:flex-row md:items-center md:justify-between">
                    <div className="mb-2 md:mb-0 md:mr-4">
                      <div className="font-medium text-secondary-100">{setting.name}</div>
                      <div className="text-sm text-secondary-400">{setting.description}</div>
                      {setting.requiresRestart && (
                        <div className="text-xs text-warning-500 mt-1">Requires server restart</div>
                      )}
                    </div>
                    
                    <div className="md:w-1/3">
                      {setting.type === 'text' && (
                        <input
                          type="text"
                          className="input-field w-full"
                          value={setting.value as string}
                          onChange={(e) => handleSettingChange(setting.name, e.target.value)}
                        />
                      )}
                      
                      {setting.type === 'number' && (
                        <input
                          type="number"
                          className="input-field w-full"
                          value={setting.value as number}
                          onChange={(e) => handleSettingChange(setting.name, Number(e.target.value))}
                        />
                      )}
                      
                      {setting.type === 'boolean' && (
                        <label className="flex items-center cursor-pointer justify-end">
                          <input
                            type="checkbox"
                            className="sr-only"
                            checked={setting.value as boolean}
                            onChange={(e) => handleSettingChange(setting.name, e.target.checked)}
                          />
                          <div className={`relative w-10 h-5 rounded-full transition ${setting.value ? 'bg-primary-600' : 'bg-secondary-600'}`}>
                            <div className={`absolute w-4 h-4 rounded-full bg-white transition-transform transform ${setting.value ? 'translate-x-5' : 'translate-x-1'} top-0.5`}></div>
                          </div>
                          <div className="ml-3 text-sm text-secondary-300">
                            {setting.value ? 'Enabled' : 'Disabled'}
                          </div>
                        </label>
                      )}
                      
                      {setting.type === 'select' && setting.options && (
                        <select
                          className="select-field w-full"
                          value={setting.value as string}
                          onChange={(e) => handleSettingChange(setting.name, e.target.value)}
                        >
                          {setting.options.map((option) => (
                            <option key={option} value={option}>
                              {option.charAt(0).toUpperCase() + option.slice(1)}
                            </option>
                          ))}
                        </select>
                      )}
                    </div>
                  </div>
                </div>
              ))
            ) : (
              <div className="py-8 text-center text-secondary-400">
                No settings found matching your search criteria.
              </div>
            )}
          </div>
          
          {/* Action Buttons */}
          <div className="flex justify-between">
            <div>
              {restartRequired && (
                <div className="text-warning-500 text-sm flex items-center">
                  <ClockIcon className="w-4 h-4 mr-1" />
                  Some changes require a server restart to take effect
                </div>
              )}
              
              {saveSuccess && (
                <div className="text-success-500 text-sm flex items-center">
                  <CheckCircleIcon className="w-4 h-4 mr-1" />
                  Settings saved successfully
                </div>
              )}
            </div>
            
            <div className="flex space-x-3">
              {restartRequired && (
                <button
                  onClick={restartServer}
                  className="btn btn-warning"
                >
                  <ArrowPathIcon className="w-4 h-4 mr-2" />
                  Restart Server
                </button>
              )}
              
              <button
                onClick={saveSettings}
                className="btn btn-primary"
                disabled={!hasChanges}
              >
                <ServerIcon className="w-4 h-4 mr-2" />
                Save Settings
              </button>
            </div>
          </div>
        </>
      )}
    </div>
  );
};

export default ServerSettings; 