// Loads all commands from the dogu integration library into this project
const doguTestLibrary = require('@cloudogu/dogu-integration-test-library')
doguTestLibrary.registerCommands()

// local commands
import './commands/nexus_api'
import './commands/nexus_gui'

beforeEach(() => {
    cy.skipMandatoryTelemetryAcknowledgement()
})
