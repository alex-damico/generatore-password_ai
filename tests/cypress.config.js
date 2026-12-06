const { defineConfig } = require('cypress');
const {
  listMcpTools,
  mcpListTables,
  mcpDescribeTable,
  mcpReadQuery,
  mcpWriteQuery,
} = require('./cypress/support/sqliteMcpClient');

module.exports = defineConfig({
  e2e: {
    baseUrl: process.env.CYPRESS_BASE_URL || 'http://localhost:3000',
    viewportWidth: 1280,
    viewportHeight: 800,
    video: false,
    screenshotOnRunFailure: false,
    defaultCommandTimeout: 10000,
    setupNodeEvents(on, config) {
      on('task', {
        mcpListTools() {
          return listMcpTools();
        },
        mcpListTables() {
          return mcpListTables();
        },
        mcpDescribeTable(tableName) {
          return mcpDescribeTable(tableName);
        },
        mcpReadQuery(query) {
          return mcpReadQuery(query);
        },
        mcpWriteQuery(query) {
          return mcpWriteQuery(query);
        },
      });

      return config;
    },
  },
});
