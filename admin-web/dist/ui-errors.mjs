// Do not expose SDK payloads, query URLs or credentials in the interface.
export function userFacingError(error,fallback='Không thể tải dữ liệu. Vui lòng thử lại.'){
  const code=String(error?.code??''),message=String(error?.message??'');
  if(/failed-precondition|requires an index|create_composite/i.test(code+' '+message))return 'Dữ liệu chưa sẵn sàng. Quản trị viên cần kiểm tra cấu hình truy vấn.';
  if(/permission-denied|unauthenticated|permission denied/i.test(code+' '+message))return 'Bạn chưa có quyền thực hiện thao tác này. Vui lòng kiểm tra tài khoản.';
  if(/unavailable|network|offline|deadline-exceeded/i.test(code+' '+message))return 'Kết nối đang gián đoạn. Vui lòng thử lại.';
  if(/resource-exhausted|quota/i.test(code+' '+message))return 'Đã đạt giới hạn xử lý. Vui lòng thử lại sau.';
  // Application validation errors are short Vietnamese sentences without SDK codes.
  // Preserve their actionable guidance while rejecting payloads and credentials.
  const readableVietnamese=/[À-ỹĐđ]/u.test(message);
  const containsPayload=/[\r\n\x00-\x1f{}<>`]|[a-z][a-z0-9+.-]*:\/\/|www\.|FirebaseError|\bstack\b|\bat [\w.]+\s*\(|\b(?:token|secret|password|authorization|credential|api[_ -]?key|private[_ -]?key)\b|\bBearer\b|-----BEGIN|[A-Za-z0-9_=-]{60}/i.test(message);
  if(!code&&message.length>0&&message.length<=350&&readableVietnamese&&!containsPayload)return message;
  return fallback;
}
export function errorPanel(h,error,fallback){
  const rawCode=String(error?.code??'');
  const code=/^(?:firestore\/|auth\/|functions\/)?(?:failed-precondition|permission-denied|unauthenticated|unavailable|deadline-exceeded|resource-exhausted|internal|invalid-argument|not-found|cancelled)$/.test(rawCode)?rawCode:'';
  return h('div',{class:'ui-error'},h('p',{class:'error',role:'alert'},userFacingError(error,fallback)),code?h('details',{class:'ui-details'},h('summary',{},'Chi tiết kỹ thuật'),h('p',{class:'muted'},'Mã lỗi (có thể sao chép để nhờ hỗ trợ):'),h('code',{},code)):null);
}
