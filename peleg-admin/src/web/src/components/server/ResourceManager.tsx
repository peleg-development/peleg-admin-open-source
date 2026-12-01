import { useState, useEffect } from 'react';
import { fetchNui } from '../../useNuiEvent';
import useNuiEvent from '../../useNuiEvent';

interface Resource {
  name: string;
  status: 'started' | 'stopped';
  author?: string;
  version?: string;
  description?: string;
}

interface ResourceManagerProps {
  isVisible: boolean;
}

const ResourceManager: React.FC<ResourceManagerProps> = ({ isVisible }) => {
  const [resources, setResources] = useState<Resource[]>([]);
  const [filteredResources, setFilteredResources] = useState<Resource[]>([]);
  const [searchTerm, setSearchTerm] = useState('');
  const [isLoading, setIsLoading] = useState(false);
  const [selectedResource, setSelectedResource] = useState<Resource | null>(null);
  const [statusFilter, setStatusFilter] = useState<'all' | 'started' | 'stopped'>('all');

  // Listen for resources list updates from the NUI
  useNuiEvent<{ resources: Resource[] }>('updateResourcesList', (data) => {
    const sortedResources = [...(data.resources || [])].sort((a, b) => a.name.localeCompare(b.name));
    setResources(sortedResources);
    setIsLoading(false);
    filterResources(sortedResources, searchTerm, statusFilter);
  });

  useEffect(() => {
    if (isVisible) {
      loadResources();
    }
  }, [isVisible]);

  useEffect(() => {
    filterResources(resources, searchTerm, statusFilter);
  }, [searchTerm, statusFilter]);

  const filterResources = (resources: Resource[], search: string, status: string) => {
    let filtered = resources;
    
    // Apply search filter
    if (search) {
      filtered = filtered.filter(resource => 
        resource.name.toLowerCase().includes(search.toLowerCase())
      );
    }
    
    // Apply status filter
    if (status !== 'all') {
      filtered = filtered.filter(resource => resource.status === status);
    }
    
    setFilteredResources(filtered);
  };

  const loadResources = async () => {
    setIsLoading(true);
    try {
      await fetchNui('getServerResources');
      // The response will be handled by the NUI event listener
    } catch (error) {
      console.error('Failed to fetch resources:', error);
      setIsLoading(false);
    }
  };

  const handleRefresh = () => {
    loadResources();
  };

  const handleStartResource = async () => {
    if (!selectedResource) return;
    
    try {
      await fetchNui<{ status: string }>('startResource', {
        resourceName: selectedResource.name
      });
      
      // Refresh the resource list after action
      setTimeout(loadResources, 1000);
    } catch (error) {
      console.error('Failed to start resource:', error);
    }
  };

  const handleStopResource = async () => {
    if (!selectedResource) return;
    
    try {
      await fetchNui<{ status: string }>('stopResource', {
        resourceName: selectedResource.name
      });
      
      // Refresh the resource list after action
      setTimeout(loadResources, 1000);
    } catch (error) {
      console.error('Failed to stop resource:', error);
    }
  };

  const handleRestartResource = async () => {
    if (!selectedResource) return;
    
    try {
      await fetchNui<{ status: string }>('restartResource', {
        resourceName: selectedResource.name
      });
      
      // Refresh the resource list after action
      setTimeout(loadResources, 1000);
    } catch (error) {
      console.error('Failed to restart resource:', error);
    }
  };

  return (
    <div className="bg-secondary-800 rounded-lg shadow-lg p-4">
      <div className="flex justify-between items-center mb-4">
        <h2 className="text-xl font-bold text-white">Resource Management</h2>
        <button 
          onClick={handleRefresh}
          className="px-3 py-1 bg-blue-600 text-white rounded hover:bg-blue-700 transition"
          disabled={isLoading}
        >
          {isLoading ? 'Loading...' : 'Refresh'}
        </button>
      </div>
      
      {/* Search and Filters */}
      <div className="flex flex-col md:flex-row gap-3 mb-4">
        <div className="flex-1">
          <input
            type="text"
            placeholder="Search resources..."
            value={searchTerm}
            onChange={(e) => setSearchTerm(e.target.value)}
            className="w-full px-3 py-2 bg-secondary-700 text-white rounded border border-secondary-600 focus:outline-none focus:border-blue-500"
          />
        </div>
        <div className="flex-shrink-0">
          <select
            value={statusFilter}
            onChange={(e) => setStatusFilter(e.target.value as any)}
            className="px-3 py-2 bg-secondary-700 text-white rounded border border-secondary-600 focus:outline-none focus:border-blue-500"
          >
            <option value="all">All Resources</option>
            <option value="started">Started</option>
            <option value="stopped">Stopped</option>
          </select>
        </div>
      </div>

      {/* Resource List */}
      <div className="overflow-hidden rounded-lg border border-secondary-700">
        <table className="min-w-full divide-y divide-secondary-700">
          <thead className="bg-secondary-900">
            <tr>
              <th scope="col" className="px-4 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
                Resource Name
              </th>
              <th scope="col" className="px-4 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
                Status
              </th>
              <th scope="col" className="px-4 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
                Version
              </th>
            </tr>
          </thead>
          <tbody className="bg-secondary-800 divide-y divide-secondary-700">
            {filteredResources.length === 0 ? (
              <tr>
                <td colSpan={3} className="px-4 py-4 text-center text-sm text-gray-400">
                  {isLoading ? 'Loading resources...' : 'No resources found'}
                </td>
              </tr>
            ) : (
              filteredResources.map((resource) => (
                <tr 
                  key={resource.name} 
                  className={`hover:bg-secondary-700 cursor-pointer ${selectedResource?.name === resource.name ? 'bg-secondary-700' : ''}`}
                  onClick={() => setSelectedResource(resource)}
                >
                  <td className="px-4 py-3 text-sm text-white">{resource.name}</td>
                  <td className="px-4 py-3 text-sm">
                    <span className={`px-2 py-1 rounded-full text-xs ${
                      resource.status === 'started' ? 'bg-green-900 text-green-300' : 'bg-red-900 text-red-300'
                    }`}>
                      {resource.status}
                    </span>
                  </td>
                  <td className="px-4 py-3 text-sm text-gray-300">{resource.version || 'N/A'}</td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>

      {/* Resource Actions */}
      {selectedResource && (
        <div className="mt-4">
          <div className="p-3 bg-secondary-900 rounded">
            <h3 className="text-white font-semibold mb-2">{selectedResource.name}</h3>
            {selectedResource.description && (
              <p className="text-gray-300 text-sm mb-2">{selectedResource.description}</p>
            )}
            {selectedResource.author && (
              <p className="text-gray-400 text-xs mb-3">Author: {selectedResource.author}</p>
            )}
            <div className="flex flex-wrap gap-2 mt-2">
              {selectedResource.status === 'stopped' ? (
                <button
                  onClick={handleStartResource}
                  className="px-3 py-1 bg-green-600 text-white rounded hover:bg-green-700 transition"
                >
                  Start
                </button>
              ) : (
                <>
                  <button
                    onClick={handleStopResource}
                    className="px-3 py-1 bg-red-600 text-white rounded hover:bg-red-700 transition"
                  >
                    Stop
                  </button>
                  <button
                    onClick={handleRestartResource}
                    className="px-3 py-1 bg-yellow-600 text-white rounded hover:bg-yellow-700 transition"
                  >
                    Restart
                  </button>
                </>
              )}
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

export default ResourceManager; 