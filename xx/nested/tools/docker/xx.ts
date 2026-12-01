export default (setup, ctx) => ({
  up: {
    command: `
cat <<EEE

command >${ctx.configPath}: up<
\\\${1} >\${1}<
\\\${2} >\${2}<
\\\${3} >\${3}<
\\\${4} >\${4}<
\\\${5} >\${5}<
XX_REST >\${XX_REST[*]}<

EEE
`,
  },
  down: {
    command: `
cat <<EEE

command >${ctx.configPath}: down<
\\\${1} >\${1}<
\\\${2} >\${2}<
\\\${3} >\${3}<
\\\${4} >\${4}<
\\\${5} >\${5}<
XX_REST >\${XX_REST[*]}<

EEE
`,
  },
  present: {
    command: `/bin/bash "${ctx.configDir}/present_arguments.sh" "\${@}"`,
  },
});
