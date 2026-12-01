"""Render aggregate operator JSON to self-contained HTML, no web service."""
import html
import json
import sys

def render(data):
    def escape(value):return html.escape(str(value),quote=True)
    def table(title,headers,rows):
        return "<section><h2>"+escape(title)+"</h2><table><thead><tr>"+"".join("<th>"+escape(h)+"</th>" for h in headers)+"</tr></thead><tbody>"+"".join("<tr>"+"".join("<td>"+escape(x)+"</td>" for x in row)+"</tr>" for row in rows)+"</tbody></table></section>"
    policy=data["policy"]
    if len(policy)!=6:raise ValueError("policy_format")
    return """<!doctype html><html lang="pt-BR"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'"><title>Astral | Operações beta</title><style>body{font:16px system-ui;color:#eee;background:#101624;margin:0;padding:24px}main{max-width:960px;margin:auto}h1,h2{color:#f4c66b}section{border:1px solid #43536c;border-radius:8px;margin:16px 0;padding:16px;background:#18263d}table{width:100%;border-collapse:collapse}td,th{text-align:left;border-bottom:1px solid #43536c;padding:8px;overflow-wrap:anywhere}p{color:#c7d2e2}</style><main><h1>Astral | Operações da beta</h1><p>Relatório local agregado. Não é uma interface de administração interativa.</p>"""+table("Política",["Configuração","Valor"],zip(["Manutenção","Build mínimo","Social","Arena","Live","Feedback"],policy))+table("Participantes",["Estado","Quantidade"],sorted(data["members"].items()))+table("Convites",["Estado","Quantidade"],[["Disponíveis",data["invites_available"]]])+table("Feedback",["Categoria","Nota","Quantidade"],data["feedback"])+table("Privacidade",["Tipo","Estado","Quantidade"],data["privacy"])+table("Comandos",["Estado","Quantidade"],sorted(data["commands"].items()))+"</main></html>"

if __name__=="__main__":
    print(render(json.load(sys.stdin)))
