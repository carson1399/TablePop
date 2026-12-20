from pathlib import Path
from html import escape
import json,zipfile
root=Path(__file__).resolve().parent
docs={}
for line in (root/'legal.txt').read_text().splitlines():
    if line.startswith('['):
        rows=docs[line[1:-1]]=[]
    else:
        pair=line.split('|')
        assert len(pair)==2
        rows.append(pair)
swift=root.parent/'game/Views/SharedGameComponents.swift'
src=swift.read_text()
a=src.index('    @ViewBuilder\n    private var privacyContent:')
b=src.index('    private func legalSection',a)
out='''    // Generated from Website/legal.txt by Website/build.py
    private var sections: [(String, String)] {
        switch docType {
'''
def local(x):
    return 'L10n.t('+', '.join(json.dumps(v,ensure_ascii=False) for v in x)+', lang: lang)'
for k,v in docs.items():
    assert len(v)%2==0
    out+='        case .'+k+':\n            return [\n'
    for h,p in zip(v[::2],v[1::2]):
        out+='                ('+local(h)+',\n                 '+local(p)+'),\n'
    out+='            ]\n'
out+='''        }
    }

'''
swift.write_text(src[:a]+out+src[b:])
docs['index']=[
['Joining a room','如何联机'],
['Connect to the same Wi-Fi and allow Local Network in Settings. Open a room on the host phone, then scan its QR code or join in the app. If the room is missing, check that the Wi-Fi allows devices to communicate.','连接同一 Wi-Fi，在系统设置中允许本地网络访问。房主创建房间后，其他人扫码或从 App 加入。找不到房间时，请检查 Wi-Fi 是否允许设备互访。'],
['Membership','会员问题'],['Restore purchases in Settings with the Apple Account used to buy Pro. For support include the game name, app version and steps. Never send passwords or room codes.','请使用原购买账户在设置中恢复购买。如需帮助，请提供游戏名、版本和复现步骤，请勿发送密码或房间码。']]
titles={'index':['Support','技术支持'],'privacy':['Privacy Policy','隐私政策'],'terms':['Terms of Use','用户协议']}
with zipfile.ZipFile(root/'tablepop.zip','w',zipfile.ZIP_DEFLATED) as z:
    for i,lang in enumerate(['en','zh']):
        def path(k,j=i):
            return ('zh-' if j else '')+k+'.html'
        for k,v in docs.items():
            title=titles[k][i]
            nav=''.join(f'<a href="{path(key)}">{val[i]}</a>' for key,val in titles.items() if key!=k)
            nav+=f'<a href="{path(k,1-i)}">'+['简体中文','English'][i]+'</a>'
            content=''.join(f'<h2>{n}. {escape(h[i])}</h2><p>{escape(p[i])}</p>' for n,(h,p) in enumerate(zip(v[::2],v[1::2]),1))
            if k=='terms':
                content+='<p><a href="https://www.apple.com/legal/internet-services/itunes/dev/stdeula/">Apple Standard EULA</a> · <a href="https://apps.apple.com/account/subscriptions">'+['Manage subscriptions','管理订阅'][i]+'</a></p>'
            html=f'''<!doctype html><html lang="{lang}"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>{title} · TablePop: Party Games</title>
<style>*{{box-sizing:border-box}}body{{margin:auto;padding:36px 6% 70px;max-width:880px;background:#10121b;color:#f7f7fa;font:16px/1.72 system-ui,sans-serif;overflow-wrap:anywhere}}header,nav{{display:flex;align-items:center;flex-wrap:wrap;gap:16px;justify-content:space-between}}strong{{font-size:23px;color:#ffd35e}}a{{color:#ffd35e;text-underline-offset:4px}}h1{{font-size:clamp(32px,6vw,48px);margin:48px 0 0;line-height:1.2}}h2{{font-size:20px;margin:32px 0 6px}}p{{margin:0;color:#c9cfde}}small{{color:#a3acbe}}footer{{border-top:1px solid #393e4e;padding-top:24px;margin-top:38px}}</style>
<header><strong>TablePop</strong><nav>{nav}</nav></header><main><h1>{title}</h1><small>TablePop: Party Games · {['Updated December 14, 2026','更新于 2026 年 12 月 14 日'][i]}</small>{content}</main><footer><a href="mailto:carsonstudio.apps@gmail.com">carsonstudio.apps@gmail.com</a></footer></html>'''
            z.writestr(path(k),html)
