/* Script de envio do app Top Motorista para a planilha 2027 e recibo por e-mail.
   Cole em script.google.com, Implantar > Nova implantação > App da Web
   (Executar como: eu / Quem tem acesso: qualquer pessoa), autorize e copie o link. */
const SHEET_ID = '1BNeKaXlb0KKQhHDjtvQha_SXKSmPeGdqfi0IuaGG1n4';
const TOKEN = '20f114b652d7fe2122f1';
const DE = 'contato@toptransportesexecutivo.com.br';
const NOME = 'Top Transportes Executivo';
const ABA = 'Corridas do App';

function doPost(e) {
  try {
    const d = JSON.parse(e.postData.contents);
    if (d.token !== TOKEN) return resp('token invalido');
    if (d.tipo === 'recibo') { recibo(d); return resp('ok'); }
    lancar(d); return resp('ok');
  } catch (err) { return resp('erro: ' + err); }
}
function aba() {
  const ss = SpreadsheetApp.openById(SHEET_ID);
  let s = ss.getSheetByName(ABA);
  if (!s) { s = ss.insertSheet(ABA); s.appendRow(['Data','Hora','Motorista','Corridas','Valor (R$)','Km','Dinamica','Origem','Destino','Tipo','ID']); s.setFrozenRows(1); }
  return s;
}
function lancar(d) {
  const s = aba(), t = new Date(Number(d.ts) || Date.now()), tz = 'America/Sao_Paulo';
  if (d.id) { const n = Math.max(s.getLastRow() - 1, 1); const ids = s.getRange(2, 11, n, 1).getValues().flat().map(String); if (ids.indexOf(String(d.id)) >= 0) return; }
  s.appendRow([Utilities.formatDate(t, tz, 'dd/MM/yyyy'), Utilities.formatDate(t, tz, 'HH:mm'), d.motorista || '', 1, Number(d.valor) || 0, d.fixo ? '' : (Number(d.km) || 0), Number(d.dinamica) > 1 ? d.dinamica + 'x' : '', d.origem || '', d.destino || '', d.fixo ? 'Valor fixo' : 'Taximetro', String(d.id || '')]);
}
function recibo(d) {
  const blob = Utilities.newBlob(Utilities.base64Decode(d.png), 'image/png', 'recibo-top.png');
  const valor = 'R$ ' + (Number(d.valor) || 0).toFixed(2).replace('.', ',');
  const corpo = 'Ola,\n\nSegue em anexo o recibo da sua corrida com a ' + NOME + '.\n\nValor: ' + valor + '\n\nAtenciosamente,\n' + NOME + '\n(54) 99957-1460\n\nEste documento e um recibo, nao e nota fiscal.';
  const ass = 'Recibo da sua corrida - ' + NOME;
  try { GmailApp.sendEmail(d.email, ass, corpo, { from: DE, name: NOME, attachments: [blob] }); }
  catch (err) { GmailApp.sendEmail(d.email, ass, corpo, { name: NOME, replyTo: DE, attachments: [blob] }); }
}
function resp(t) { return ContentService.createTextOutput(t).setMimeType(ContentService.MimeType.TEXT); }
