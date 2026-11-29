import {demoRevenue} from './revenue-model.mjs';
import {dashboardPeriod, formatCount, formatMoney, registeredAccountSummary} from './dashboard-model.mjs';
import {adminIcon} from './admin-shell.mjs';
import {liveScope,observe} from './live-scope.mjs';
import {verifiedRevenue,formatNanos} from './verified-revenue.mjs';

const loads = new WeakMap();
const periods = [['month','Tháng này'], ['today','Hôm nay'], ['week','7 ngày qua'], ['days30','30 ngày qua']];
const dateLabel = key => key.split('-').reverse().join('/');

export async function dashboardPage({host, api, h, button, openPage, errorMessage, isCurrent, initialPreset = 'month',initialRevenueMode='production',onDispose}) {
  const revision = (loads.get(host) ?? 0) + 1;
  loads.set(host, revision);
  const scope = liveScope(host,() => isCurrent() && loads.get(host) === revision,onDispose), current = scope.current;
  const revenueScopeHost = {},accountsScopeHost={},configScopeHost={}; let stopRevenue,stopAccounts,stopConfig;
  let revenueTurn = 0, countsTurn = 0, configTurn = 0, preset = initialPreset, registered = null, syncedCount = null;
  let latestCounts = null, latestConfig = null, latestRevenueSnapshot = null;
  let chartTab = initialRevenueMode === 'demo' ? 'revenue' : 'system';

  // Top 4 balanced KPI cards: Accounts, Food Catalog, Admin Activity, Premium Revenue
  const account = h('section',{class:'stat',id:'dashboard-accounts'});
  const catalogCard = h('section',{class:'stat',id:'dashboard-catalog'});
  const activityCard = h('section',{class:'stat',id:'dashboard-activity'});
  const revenueCard = h('section',{class:'stat',id:'dashboard-revenue'});
  const metrics = h('div',{class:'stats dashboard-stats'},account,catalogCard,activityCard,revenueCard);

  // Secondary Premium metric nodes (rendered inside the Revenue summary strip so
  // the top KPI row stays balanced while preserving all DOM IDs & live updates)
  const transactionsCard = h('div',{class:'dashboard-mini-stat',id:'dashboard-transactions'});
  const buyersCard = h('div',{class:'dashboard-mini-stat',id:'dashboard-buyers'});

  const chart = h('section',{class:'panel dashboard-chart',id:'dashboard-chart'});
  const latest = h('section',{class:'panel',id:'dashboard-latest'});
  const operations = h('section',{class:'panel',id:'dashboard-operations'});
  const features = h('section',{class:'panel',id:'dashboard-features'});
  const side = h('div',{class:'dashboard-side'},features,operations);
  const revenueStatus = h('p',{class:'muted dashboard-status-note',id:'dashboard-revenue-status','aria-live':'polite'});
  const modeNotice = h('p',{class:'notice local dashboard-demo'});
  const selector = h('select',{'aria-label':'Kỳ doanh thu',id:'dashboard-period',onChange:() => {preset = selector.value;loadRevenue();}},
    ...periods.map(([value,label]) => h('option',{value},label)));
  selector.value = preset;
  const periodLabel = h('span',{class:'dashboard-period-label'});
  let revenueMode=initialRevenueMode;
  const source=h('select',{id:'dashboard-revenue-source','aria-label':'Nguồn doanh thu',onChange:()=>{revenueMode=source.value;if(revenueMode==='demo')chartTab='revenue';loadRevenue();}},...['production','test','demo'].map(value=>h('option',{value},value==='production'?'Google Play · tiền thật':value==='test'?'Google Play · thử nghiệm':'Demo mô phỏng')));
  source.value=revenueMode;
  const message = error => errorMessage?.(error) ?? error.message;

  function stat(node, label, value, foot, {compact = false, accent = false} = {}) {
    const icon = {
      'dashboard-accounts':'user_directory',
      'dashboard-catalog':'food_catalog',
      'dashboard-activity':'admin_audit',
      'dashboard-revenue':'revenue',
    }[node.id] ?? 'overview';
    const feature = {
      'dashboard-accounts':'profile',
      'dashboard-catalog':'nutrition',
      'dashboard-activity':'report',
      'dashboard-revenue':'premium',
    }[node.id] ?? 'profile';
    node.className = `stat feature-${feature}${accent ? ' stat-accent' : ''}`;
    const numClass = (node.id === 'dashboard-catalog' || node.id === 'dashboard-activity')
      ? `kpi-number${compact ? ' stat-unavailable' : ''}`
      : `stat-number${compact ? ' stat-unavailable' : ''}`;
    node.replaceChildren(
      h('div',{class:'stat-label'},label),
      h('div',{class:numClass},value),
      h('div',{class:'stat-foot'},foot),
      h('span',{class:'stat-symbol','aria-hidden':'true'},adminIcon(icon)),
    );
  }

  function miniStat(node, label, value, foot) {
    node.replaceChildren(
      h('span',{class:'dashboard-mini-label'},label),
      h('strong',{class:'stat-number dashboard-mini-value'},value),
      h('span',{class:'dashboard-mini-foot'},foot),
    );
  }

  function renderOperationsKpis() {
    if (!latestCounts) {
      stat(catalogCard,'Kho thực phẩm','—','Đang tải danh mục…');
      stat(activityCard,'Thao tác quản trị','—','Đang tải nhật ký…');
      return;
    }
    stat(catalogCard,'Kho thực phẩm',formatCount(latestCounts[0]),'Món ăn & vi chất dùng chung');
    stat(activityCard,'Thao tác quản trị',formatCount(latestCounts[3]),`${formatCount(latestCounts[2])} tài khoản tạm khóa`);
  }

  function revenueState(text) {
    stat(revenueCard,'Doanh thu Premium','—',text,{accent:true});
    miniStat(transactionsCard,'Đơn đã thanh toán','—',text);
    miniStat(buyersCard,'Khách mua Premium','—',text);
  }

  function renderAccounts() {
    if (registered) {
      const updated = new Intl.DateTimeFormat('vi-VN',{dateStyle:'short',timeStyle:'short',timeZone:'Asia/Ho_Chi_Minh'}).format(new Date(registered.updatedAt));
      stat(account,'Tổng tài khoản đăng ký',formatCount(registered.count),`Bản thống kê lúc ${updated} · ${registered.live?'đồng bộ trực tiếp':'cập nhật thủ công'}`);
    } else stat(account,'Tổng tài khoản đăng ký','Chưa có số liệu',syncedCount === null
      ? 'Chưa đồng bộ thống kê từ Firebase Auth' : `${formatCount(syncedCount)} tài khoản đã đồng bộ từ app`,{compact:true});
    renderCenterPanel();
  }

  function renderCenterPanel() {
    if (latestRevenueSnapshot?.error) {
      chart.replaceChildren(
        h('div',{class:'panel-title'},h('h2',{},'Doanh thu Premium')),
        h('p',{class:'error',role:'alert'},message(latestRevenueSnapshot.error)),
        button('Thử tải doanh thu',loadRevenue),
      );
      return;
    }

    const tabs = h('div',{class:'dashboard-tabs',role:'tablist','aria-label':'Chế độ xem tổng quan'},
      h('button',{
        type:'button',
        role:'tab',
        'aria-selected':String(chartTab === 'system'),
        class:`dashboard-tab${chartTab === 'system' ? ' active' : ''}`,
        onClick:() => { chartTab = 'system'; renderCenterPanel(); },
      },'Vận hành hệ thống'),
      h('button',{
        type:'button',
        role:'tab',
        'aria-selected':String(chartTab === 'revenue'),
        class:`dashboard-tab${chartTab === 'revenue' ? ' active' : ''}`,
        onClick:() => { chartTab = 'revenue'; renderCenterPanel(); },
      },'Doanh thu Premium'),
    );

    const premiumStrip = h('div',{class:'dashboard-mini-strip'},transactionsCard,buyersCard);

    if (chartTab === 'system') {
      const regCount = registered?.count ?? 0;
      const syncCount = syncedCount ?? 0;
      const foodCount = latestCounts?.[0] ?? 0;
      const auditCount = latestCounts?.[3] ?? 0;
      const blockedCount = latestCounts?.[2] ?? 0;
      const syncPct = regCount > 0 ? Math.min(100, Math.round((syncCount / regCount) * 100)) : 0;
      const scannerOn = latestConfig?.foodScannerEnabled === true;
      const chatbotOn = latestConfig?.chatbotEnabled === true;
      const maintOn = latestConfig?.maintenanceMode === true;

      chart.replaceChildren(
        h('div',{class:'panel-title'},h('h2',{},'Bức tranh hệ thống'),tabs),
        systemOverviewChart([
          {label:'Kho thực phẩm',value:foodCount,unit:'món',tone:'green'},
          {label:'Nhật ký quản trị',value:auditCount,unit:'thao tác',tone:'purple'},
          {label:'Tài khoản đăng ký',value:regCount,unit:'tài khoản',tone:'blue'},
          {label:'Đã đồng bộ app',value:syncCount,unit:'tài khoản',tone:'teal'},
        ],h),
        h('div',{class:'dashboard-pulse-grid'},
          h('div',{class:'dashboard-pulse-item'},
            h('span',{},'Tỷ lệ đồng bộ app'),
            h('strong',{},`${syncPct}%`),
          ),
          h('div',{class:'dashboard-pulse-item'},
            h('span',{},'Tính năng AI đang bật'),
            h('strong',{},`${(scannerOn ? 1 : 0) + (chatbotOn ? 1 : 0)} / 2`),
          ),
          h('div',{class:'dashboard-pulse-item'},
            h('span',{},'An toàn hệ thống'),
            h('strong',{},maintOn ? 'Đang bảo trì' : blockedCount > 0 ? `${blockedCount} khóa` : 'Ổn định'),
          ),
        ),
        h('div',{class:'dashboard-revenue-compact'},
          h('div',{class:'dashboard-revenue-compact-head'},
            h('span',{},revenueMode === 'demo' ? 'Tóm tắt Premium · Demo' : 'Tóm tắt Premium trong kỳ'),
            button('Mở báo cáo doanh thu',() => openPage('revenue')),
          ),
          premiumStrip,
          revenueStatus,
        ),
      );
      return;
    }

    // Revenue tab
    if (!latestRevenueSnapshot) {
      chart.replaceChildren(
        h('div',{class:'panel-title'},h('h2',{},'Doanh thu Premium'),tabs),
        h('p',{class:'loading'},'Đang tải tổng quan doanh thu…'),
      );
      return;
    }

    if (latestRevenueSnapshot.mode === 'demo') {
      const report = latestRevenueSnapshot.report;
      chart.replaceChildren(
        h('div',{class:'panel-title'},h('h2',{},'Doanh thu Premium theo ngày'),tabs),
        premiumStrip,
        !report.count ? h('p',{class:'chart-empty'},'Chưa có giao dịch Premium demo trong kỳ này.') : null,
        revenueChart(report.days,h,chart.clientWidth ? Math.max(260,Math.min(640,chart.clientWidth - 46)) : 640),
        revenueStatus,
      );
      return;
    }

    const report = latestRevenueSnapshot.report;
    chart.replaceChildren(
      h('div',{class:'panel-title'},h('h2',{},'Doanh thu theo tiền tệ'),tabs),
      premiumStrip,
      report.currencies.length
        ? h('div',{class:'dashboard-currency-list'},...report.currencies.map(g =>
            h('div',{class:'dashboard-currency-row'},
              h('strong',{},g.currency),
              h('span',{},`Thu ${formatNanos(g.total,g.currency)} · Hoàn ${formatNanos(g.refunded,g.currency)}`),
              h('span',{class:'dashboard-currency-net'},formatNanos(g.net,g.currency)))))
        : h('div',{class:'dashboard-empty-box'},
            h('p',{class:'empty'},'Chưa có giao dịch Google Play trong kỳ này.'),
            h('p',{class:'muted'},'Doanh thu thực nhận theo từng tiền tệ sẽ hiển thị tại đây ngay khi có giao dịch Premium từ Google Play.')),
      revenueStatus,
    );
  }

  async function loadRegistered() {
    try {
      return await observe(scope,api,'watchRegisteredAccounts',[],data=>{
        try {registered=registeredAccountSummary(data);} catch {registered=null;}
        renderAccounts();
      },()=>{registered=null;renderAccounts();},()=>api.registeredAccounts());
    } catch {
      if (current()) {registered = null;renderAccounts();}
    }
  }

  async function loadAccounts() {
    stopAccounts?.();const accountScope=liveScope(accountsScopeHost,current,scope.add);stopAccounts=accountScope.stop;
    const turn = ++countsTurn, active = () => current() && turn === countsTurn;
    operations.replaceChildren(h('p',{class:'loading'},'Đang tải số liệu vận hành…'));
    try {
      return await observe(accountScope,api,'watchCounts',[],counts=>{
      if (!active()) return;
      if (!Array.isArray(counts) || counts.length !== 4) throw Error('Số liệu thống kê chưa hợp lệ.');
      latestCounts = counts;
      const values = counts.map(formatCount);
      syncedCount = counts[1];
      renderOperationsKpis();
      renderAccounts();
      operations.replaceChildren(
        h('div',{class:'panel-title'},h('h2',{},'Tài khoản & vận hành'),button('Xem tài khoản',() => openPage('user_directory'))),
        h('dl',{class:'dashboard-counts'},...[[1,'Tài khoản đã đồng bộ'],[2,'Tài khoản tạm khóa'],[0,'Món trong danh mục'],[3,'Thao tác quản trị']].map(([i,label]) =>
          h('div',{},h('dt',{},label),h('dd',{},values[i])))),
        h('details',{class:'dashboard-account-help'},h('summary',{},'Cách tính tài khoản'),
          h('p',{class:'muted dashboard-source'},'Tổng đăng ký lấy từ Firebase Authentication (gồm cả admin và tài khoản chưa xác minh). Nếu chưa có bản thống kê đầy đủ thì hiển thị “Chưa có số liệu”.')),
        button('Xem nhật ký quản trị',() => openPage('admin_audit')));
      },error=>{latestCounts=null;syncedCount=null;renderOperationsKpis();renderAccounts();operations.replaceChildren(h('p',{class:'error',role:'alert'},message(error)),button('Thử tải tài khoản',loadAccounts));},()=>api.counts());
    } catch (error) {
      if (!active()) return;
      latestCounts = null;syncedCount = null;renderOperationsKpis();renderAccounts();
      operations.replaceChildren(h('h2',{},'Tài khoản & vận hành'),h('p',{class:'error',role:'alert'},message(error)),button('Thử tải tài khoản',loadAccounts));
    }
  }

  async function loadConfig() {
    stopConfig?.();const configScope=liveScope(configScopeHost,current,scope.add);stopConfig=configScope.stop;
    const turn = ++configTurn, active = () => current() && turn === configTurn;
    features.replaceChildren(h('p',{class:'loading'},'Đang tải trạng thái hệ thống…'));
    try {
      return await observe(configScope,api,'watchConfig',[],config=>{
      if (!active()) return;
      latestConfig = config;
      features.replaceChildren(h('div',{class:'panel-title'},h('h2',{},'Trạng thái hệ thống'),button('Điều chỉnh',() => openPage('app_config'))));
      for (const [label,key,isMaintenance] of [
        ['Quét món bằng AI','foodScannerEnabled',false],
        ['AI Chatbot','chatbotEnabled',false],
        ['Chế độ bảo trì','maintenanceMode',true],
      ]) {
        const value = config?.[key], known = typeof value === 'boolean';
        const statusText = isMaintenance
          ? (known ? (value ? 'Đang bảo trì' : 'Hoạt động bình thường') : 'Mặc định · Tắt')
          : (known ? (value ? 'Đang bật' : 'Đang tắt') : 'Mặc định · Tắt');
        const pillClass = isMaintenance
          ? (known ? (value ? 'pill warn' : 'pill') : 'pill off')
          : `pill${known && value ? '' : ' off'}`;
        features.append(h('div',{class:'feature-card'},h('strong',{},label),h('span',{class:pillClass},statusText)));
      }
      renderCenterPanel();
      },error=>{latestConfig=null;features.replaceChildren(h('p',{class:'error',role:'alert'},message(error)),button('Thử tải cấu hình',loadConfig));renderCenterPanel();},()=>api.config());
    } catch (error) {
      if (active()) {latestConfig=null;features.replaceChildren(h('h2',{},'Trạng thái hệ thống'),h('p',{class:'error',role:'alert'},message(error)),button('Thử tải cấu hình',loadConfig));renderCenterPanel();}
    }
  }

  async function loadRevenue() {
    stopRevenue?.();
    const revenueScope=liveScope(revenueScopeHost,current,scope.add);stopRevenue=revenueScope.stop;
    const turn = ++revenueTurn, active = () => current() && turn === revenueTurn;
    const range = {...dashboardPeriod(preset),...(revenueMode!=='demo'?{environment:revenueMode}:{})},kind=revenueMode==='demo'?'demo_premium_transactions':'premium_transactions';
    modeNotice.hidden = revenueMode === 'production';
    modeNotice.textContent = revenueMode === 'demo'
      ? 'PREMIUM DEMO · KHÔNG THU TIỀN. Chỉ hiển thị số tiền mô phỏng.'
      : revenueMode === 'test'
      ? 'GOOGLE PLAY THỬ NGHIỆM · KHÔNG CỘNG VÀO TIỀN THẬT.'
      : '';
    periodLabel.textContent = `${dateLabel(range.start)} – ${dateLabel(range.end)}`;
    latestRevenueSnapshot = null;
    revenueState('Đang tải…');
    revenueStatus.textContent = 'Đang tổng hợp dữ liệu trong kỳ…';
    renderCenterPanel();
    latest.replaceChildren(h('p',{class:'loading'},'Đang tải giao dịch gần đây…'));
    try {
      return await observe(revenueScope,api,'watchRange',[kind,range],rows=>{
      if (!active()) return;
      if(revenueMode!=='demo'){
        const report=verifiedRevenue(rows,range),amounts=report.currencies.map(g=>formatNanos(g.net,g.currency));
        stat(revenueCard,'Doanh thu Premium',amounts.join(' · ')||'0 ₫',report.unresolved ? `${report.unresolved} đơn chờ đối soát` : `${formatCount(report.count)} đơn · ${formatCount(report.buyers)} khách`,{accent:true});
        miniStat(transactionsCard,'Đơn đã thanh toán',formatCount(report.count),'Giao dịch xác nhận');
        miniStat(buyersCard,'Khách mua Premium',formatCount(report.buyers),'Tài khoản trong kỳ');
        revenueStatus.textContent='Đồng bộ từ máy chủ Google Play · chưa trừ phí nền tảng và thuế.';
        latestRevenueSnapshot = {mode:revenueMode,report};
        if (report.count > 0) chartTab = 'revenue';
        renderCenterPanel();
        latest.replaceChildren(h('div',{class:'panel-title'},h('h2',{},'Giao dịch Google Play gần đây'),button('Xem báo cáo & xuất Excel',()=>openPage('revenue'))));
        if (!report.transactions.length) {
          latest.append(h('p',{class:'empty'},'Chưa có giao dịch Google Play nào trong kỳ đã chọn.'));
        } else {
          latest.append(h('div',{class:'table-wrap'},h('table',{},h('thead',{},h('tr',{},...['Đơn Google Play','UID','Còn sau hoàn','Trạng thái'].map(label=>h('th',{},label)))),h('tbody',{},...report.transactions.slice(0,5).map(r=>h('tr',{},h('td',{},r.orderId),h('td',{},r.uid),h('td',{},r.netNanos==null||r.reconciliationPending?'Chờ đối soát':formatNanos(r.netNanos,r.currency)),h('td',{},r.reconciliationPending?'Chờ đối soát':r.status)))))));
        }
        return;
      }
      const report = demoRevenue(rows,[],range);
      stat(revenueCard,'Doanh thu Premium · demo',formatMoney(report.amountVnd),`${formatCount(report.count)} giao dịch · ${formatCount(report.buyers)} khách`,{accent:true});
      miniStat(transactionsCard,'Đơn đã thanh toán · demo',formatCount(report.count),'Giao dịch mô phỏng');
      miniStat(buyersCard,'Khách mua Premium · demo',formatCount(report.buyers),'Tài khoản trong kỳ');
      const time = new Intl.DateTimeFormat('vi-VN',{hour:'2-digit',minute:'2-digit',timeZone:'Asia/Ho_Chi_Minh'}).format(new Date());
      revenueStatus.textContent = `Cập nhật lúc ${time} · ${formatCount(report.count)} giao dịch demo trong kỳ.`;
      latestRevenueSnapshot = {mode:'demo',report};
      chartTab = 'revenue';
      renderCenterPanel();
      latest.replaceChildren(h('div',{class:'panel-title'},h('h2',{},'Giao dịch gần đây'),button('Xem báo cáo & xuất Excel',() => openPage('revenue'))));
      if (!report.count) latest.append(h('p',{class:'empty'},'Giao dịch mới sẽ xuất hiện tại đây sau khi người dùng mua gói demo.'));
      else {
        const table = h('table',{},h('thead',{},h('tr',{},...['Thời điểm (VN)','Tài khoản (UID)','Số tiền demo'].map(title => h('th',{},title)))),
          h('tbody',{},...report.transactions.slice(0,5).map(row => h('tr',{},
            h('td',{},new Intl.DateTimeFormat('vi-VN',{dateStyle:'short',timeStyle:'short',timeZone:'Asia/Ho_Chi_Minh'}).format(new Date(row.at))),
            h('td',{class:'dashboard-uid'},row.uid),h('td',{class:'number'},formatMoney(row.amountVnd))))));
        latest.append(h('div',{class:'table-wrap',tabIndex:0,'aria-label':'5 giao dịch Premium demo gần nhất trong kỳ'},table));
      }
      },showRevenueError,()=>api.exportRange(kind,{...range,isCurrent:active}));
    } catch (error) {showRevenueError(error);}
    function showRevenueError(error) {
      if (!active()) return;
      latestRevenueSnapshot = {error};
      revenueState('Chưa tải được kỳ này');
      revenueStatus.textContent = 'Chưa có tổng doanh thu được xác nhận cho kỳ này.';
      renderCenterPanel();
      latest.replaceChildren(h('h2',{},'Giao dịch gần đây'),h('p',{class:'muted'},'Chưa nhận đủ dữ liệu. Chờ kết nối lại hoặc chọn kỳ ngắn hơn.'));
    }
  }

  host.replaceChildren(h('div',{class:'dashboard-toolbar'},
      h('label',{class:'filter-field'},'Nguồn',source),h('label',{class:'filter-field'},'Kỳ',selector),periodLabel,button('Tải lại dashboard',() => dashboardPage({host,api,h,button,openPage,errorMessage,isCurrent,initialPreset:preset,initialRevenueMode:revenueMode,onDispose}))),
    modeNotice,
    metrics,
    h('div',{class:'dashboard-hero-grid'},chart,side),
    latest);
  renderOperationsKpis();
  renderAccounts();
  if(api.watchRange){
    let midnightTimer;
    function scheduleDay(){
      const day=86400000,offset=7*3600000;
      const next=(Math.floor((Date.now()+offset)/day)+1)*day-offset;
      midnightTimer=setTimeout(()=>{if(current()){loadRevenue();scheduleDay();}},next-Date.now()+100);
      midnightTimer.unref?.();
    }
    scheduleDay();scope.add(()=>clearTimeout(midnightTimer));
  }
  await Promise.allSettled([loadRegistered(),loadAccounts(),loadConfig(),loadRevenue()]);
}

function systemOverviewChart(items, h) {
  // CSP-safe SVG horizontal bar chart (zero inline CSS) showing real HealthMate scale.
  const svg = (tag, props = {}, ...children) => {
    const node = document.createElementNS('http://www.w3.org/2000/svg', tag);
    for (const [key, value] of Object.entries(props)) node.setAttribute(key, String(value));
    node.append(...children.map(child => typeof child === 'string' ? document.createTextNode(child) : child));
    return node;
  };
  const width = 560, rowH = 44, topPad = 8, barLeft = 148, barWidth = 316;
  const maxVal = Math.max(...items.map(i => i.value), 1);
  const totalH = topPad * 2 + items.length * rowH;
  const chartSvg = svg('svg', {
    viewBox: `0 0 ${width} ${totalH}`,
    role: 'img',
    'aria-label': 'Biểu đồ phân bổ dữ liệu hệ thống HealthMate',
    class: 'dashboard-system-svg',
  });
  items.forEach((item, idx) => {
    const y = topPad + idx * rowH;
    // Use logarithmic-assisted minimum visibility so small counts (e.g. 3 accounts vs 1,604 foods) remain clearly visible
    const ratio = item.value <= 0 ? 0 : Math.max(0.06, Math.log10(item.value + 1) / Math.log10(maxVal + 1));
    const filledW = Math.round(barWidth * ratio);
    chartSvg.append(
      svg('text', {x: 0, y: y + 24, class: 'sys-chart-label'}, item.label),
      svg('rect', {x: barLeft, y: y + 11, width: barWidth, height: 18, rx: 9, class: 'sys-chart-track'}),
      filledW > 0 ? svg('rect', {x: barLeft, y: y + 11, width: filledW, height: 18, rx: 9, class: `sys-chart-bar tone-${item.tone}`}) : '',
      svg('text', {x: barLeft + barWidth + 12, y: y + 24, class: 'sys-chart-value'}, `${formatCount(item.value)} ${item.unit}`),
    );
  });
  return h('div',{class:'dashboard-system-chart-wrap'},chartSvg);
}

function revenueChart(days,h,width = 640) {
  // SVG geometry uses presentation attributes so the chart also works under
  // Hosting's style-src 'self' policy (no inline CSS or chart dependency).
  const svg = (tag,props = {},...children) => {
    const node = document.createElementNS('http://www.w3.org/2000/svg',tag);
    for (const [key,value] of Object.entries(props)) node.setAttribute(key,String(value));
    node.append(...children.map(child => typeof child === 'string' ? document.createTextNode(child) : child));
    return node;
  };
  const max = Math.max(...days.map(day => day.amountVnd),20000), left = 70, top = 24, height = width < 420 ? 160 : 236, plotWidth = width - left - 20;
  const step = plotWidth / Math.max(days.length - 1,1);
  const plot = svg('svg',{viewBox:`0 0 ${width} ${height + 94}`,role:'img','aria-label':'Biểu đồ đường doanh thu Premium mô phỏng theo ngày',class:'dashboard-revenue-svg'},
    svg('title',{},'Doanh thu Premium mô phỏng theo ngày. Mở bảng số liệu để xem giá trị từng ngày.'));
  plot.append(svg('defs',{},svg('linearGradient',{id:'revenue-area-fill',x1:'0',y1:'0',x2:'0',y2:'1'},
    svg('stop',{offset:'0%',class:'chart-area-stop-top'}),svg('stop',{offset:'100%',class:'chart-area-stop-bottom'}))));
  for (let i = 0; i <= 2; i++) {
    const y = top + height * i / 2;
    plot.append(svg('line',{x1:left,x2:left + plotWidth,y1:y,y2:y,class:'chart-grid'}),
      svg('text',{x:left - 10,y:y + 4,'text-anchor':'end',class:'chart-label'},Math.round(max * (1 - i / 2)).toLocaleString('vi-VN')));
  }
  const labelEvery = Math.max(1,Math.ceil((days.length - 1) / Math.max(2,Math.floor(plotWidth / 85))));
  const points = days.map((day,i) => ({x:days.length === 1 ? left + plotWidth / 2 : left + i * step,y:top + height - day.amountVnd / max * height,day}));
  const line = points.map((point,i) => `${i ? 'L' : 'M'}${point.x} ${point.y}`).join(' ');
  if (points.length) plot.append(svg('path',{d:`${line} L${points.at(-1).x} ${top + height} L${points[0].x} ${top + height} Z`,class:'chart-area'}),svg('path',{d:line,class:'chart-line'}));
  points.forEach(({x,y,day},i) => {
    plot.append(svg('circle',{cx:x,cy:y,r:days.length > 15 ? 2.5 : 4,class:'chart-dot'},
      svg('title',{},`${dateLabel(day.day)}: ${formatMoney(day.amountVnd)}, ${day.transactions} giao dịch demo`)));
    if (i % labelEvery === 0 || i === days.length - 1) plot.append(svg('text',{
      x,y:top + height + 30,'text-anchor':'middle',class:'chart-label'},day.day.slice(5).split('-').reverse().join('/')));
  });
  return h('div',{},plot,h('details',{class:'dashboard-chart-data'},h('summary',{},'Xem số liệu từng ngày'),
    h('div',{class:'table-wrap'},h('table',{},h('thead',{},h('tr',{},...['Ngày (VN)','Giao dịch demo','Doanh thu demo'].map(label => h('th',{},label)))),
      h('tbody',{},...days.map(day => h('tr',{},h('td',{},dateLabel(day.day)),h('td',{},formatCount(day.transactions)),h('td',{},formatMoney(day.amountVnd)))))))));
}
