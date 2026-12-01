export default (setup, ctx) => ({
  say: {
    command: `
cat <<EEE

command >${ctx.configPath}: say<
\\\${1} >\${1}<
\\\${2} >\${2}<
\\\${3} >\${3}<
\\\${4} >\${4}<
\\\${5} >\${5}<
XX_REST >\${XX_REST[*]}<

EEE
`,
  },
  docker: {
    command: `
cat <<EEE

command >${ctx.configPath}: docker<
\\\${1} >\${1}<
\\\${2} >\${2}<
\\\${3} >\${3}<
\\\${4} >\${4}<
\\\${5} >\${5}<
XX_REST >\${XX_REST[*]}<

EEE
shopt -s expand_aliases && source ~/.bashrc
xx --config "${ctx.configDir}/docker/xx.ts" "\${XX_REST[@]}"
`,
  },
});
