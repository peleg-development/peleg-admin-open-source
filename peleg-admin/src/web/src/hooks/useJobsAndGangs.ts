import { useEffect, useState } from 'react';
import { Job, Gang, Group } from '../types/player';
import { getPlayerManagementSettings, useUiConfig } from './useUiConfig';

export const useJobsAndGangs = () => {
  const uiConfig = useUiConfig();
  const managementSettings = getPlayerManagementSettings(uiConfig);
  const [jobs, setJobs] = useState<Job[]>([]);
  const [gangs, setGangs] = useState<Gang[]>([]);
  const [groups, setGroups] = useState<Group[]>([]);
  const [isLoading, setIsLoading] = useState(true);

  useEffect(() => {
    let cancelled = false;

    const fetchData = async () => {
      setIsLoading(true);

      try {
        if (managementSettings.showJobManagement && !managementSettings.useJobTextInput) {
          const jobsResponse = await fetch('https://peleg-admin/getJobs', {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json; charset=UTF-8',
            },
            body: JSON.stringify({})
          });

          const jobsData = await jobsResponse.json();
          if (!cancelled) {
            setJobs(jobsData.status === 'ok' && Array.isArray(jobsData.jobs) ? jobsData.jobs : []);
          }
        } else if (!cancelled) {
          setJobs([]);
        }

        if (managementSettings.showGangManagement && !managementSettings.useGangTextInput) {
          const gangsResponse = await fetch('https://peleg-admin/getGangs', {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json; charset=UTF-8',
            },
            body: JSON.stringify({})
          });

          const gangsData = await gangsResponse.json();
          if (!cancelled) {
            setGangs(gangsData.status === 'ok' && Array.isArray(gangsData.gangs) ? gangsData.gangs : []);
          }
        } else if (!cancelled) {
          setGangs([]);
        }

        if (managementSettings.showGroupManagement) {
          const groupsResponse = await fetch('https://peleg-admin/getGroups', {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json; charset=UTF-8',
            },
            body: JSON.stringify({})
          });

          const groupsData = await groupsResponse.json();
          if (!cancelled) {
            setGroups(groupsData.status === 'ok' && Array.isArray(groupsData.groups) ? groupsData.groups : []);
          }
        } else if (!cancelled) {
          setGroups([]);
        }
      } catch (err) {
        console.error('Error fetching management options:', err);
        if (!cancelled) {
          setJobs([]);
          setGangs([]);
          setGroups([]);
        }
      } finally {
        if (!cancelled) {
          setIsLoading(false);
        }
      }
    };

    fetchData();

    return () => {
      cancelled = true;
    };
  }, [
    managementSettings.useGangTextInput,
    managementSettings.useJobTextInput,
    managementSettings.showGangManagement,
    managementSettings.showGroupManagement,
    managementSettings.showJobManagement,
  ]);

  return {
    jobs,
    gangs,
    groups,
    isLoading,
    ...managementSettings
  };
};
