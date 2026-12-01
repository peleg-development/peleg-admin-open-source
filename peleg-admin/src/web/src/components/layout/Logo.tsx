const Logo = () => {
  return (
    <div className="flex items-center gap-3">
      <div className="w-8 h-8 flex items-center justify-center rounded-md bg-primary-600 shadow-md flex-shrink-0">
        <i className="fa-solid fa-shield-halved text-white text-sm"></i>
      </div>
      <div className="min-w-0">
        <h2 className="text-white font-semibold text-sm leading-tight m-0 whitespace-nowrap">
          Admin Panel
        </h2>
        <p className="text-secondary-400 text-xs m-0 whitespace-nowrap">
          FiveM Server Control
        </p>
      </div>
    </div>
  );
};

export default Logo; 