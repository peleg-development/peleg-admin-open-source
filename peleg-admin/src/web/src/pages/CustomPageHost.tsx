import { useMemo } from 'react';
import { useParams } from 'react-router-dom';
import { CustomAdminPage } from '../types/ui';

interface CustomPageHostProps {
  pages: CustomAdminPage[];
}

const CustomPageHost = ({ pages }: CustomPageHostProps) => {
  const { pageId } = useParams();

  const page = useMemo(
    () => pages.find((entry) => entry.id === pageId),
    [pages, pageId]
  );

  if (!page) {
    return (
      <div className="h-full flex items-center justify-center">
        <div className="text-center max-w-lg">
          <h2 className="text-xl font-semibold text-white">Custom page is not available</h2>
          <p className="mt-2 text-sm text-[#9ca3af]">
            The page was not found or your permissions changed. Try reopening the admin panel.
          </p>
        </div>
      </div>
    );
  }

  return (
    <div className="h-full">
      <div className="mb-3 flex items-center gap-2">
        <i className={`${page.icon} text-[#9ca3af]`} />
        <h2 className="text-sm font-semibold text-white">{page.label}</h2>
      </div>

      <div className="h-[calc(100%-2rem)] rounded-md overflow-hidden border border-[#252830] bg-[#0f1116]">
        <iframe
          title={page.label}
          src={page.url}
          className="w-full h-full bg-[#0f1116]"
          loading="lazy"
          referrerPolicy="no-referrer"
        />
      </div>
    </div>
  );
};

export default CustomPageHost;
