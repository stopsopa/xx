export default (setup, ctx) => ({
  hello: {
    command: `
cat <<EEE

command >${ctx.configPath}: hello<
\\\${1} >\${1}<
\\\${2} >\${2}<
\\\${3} >\${3}<
\\\${4} >\${4}<
\\\${5} >\${5}<
XX_REST >\${XX_REST[*]}<

EEE
`,
  },
  tools: {
    command: `
cat <<EEE

command >${ctx.configPath}: tools<
\\\${1} >\${1}<
\\\${2} >\${2}<
\\\${3} >\${3}<
\\\${4} >\${4}<
\\\${5} >\${5}<
XX_REST >\${XX_REST[*]}<

EEE
shopt -s expand_aliases && source ~/.bashrc
xx --config "${ctx.configDir}/tools/xx.ts" "\${XX_REST[@]}"
`,
  },
});
