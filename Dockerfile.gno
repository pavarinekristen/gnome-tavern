# Toolchain do Gno num Linux. Dois motivos, os dois registrados no friction log:
#
# 1. O CLI do Gno tem defeito de separador de caminho no Windows: ele monta
#    "gno.land\p\demo\avl" e depois recusa o proprio caminho com "bad pkg path".
# 2. O binario instalado por "go install" nao enxerga as bibliotecas padrao do
#    GnoVM nem os pacotes de exemplo, entao o jeito que funciona e compilar do
#    codigo-fonte com GNOROOT apontando para o repositorio clonado.
FROM golang:1.26-bookworm

RUN git clone --depth 1 https://github.com/gnolang/gno.git /gno

WORKDIR /gno
RUN go build -o /usr/local/bin/gno ./gnovm/cmd/gno \
 && CGO_ENABLED=0 go build -o /usr/local/bin/gnokey ./gno.land/cmd/gnokey

ENV GNOROOT=/gno
WORKDIR /gno/examples
