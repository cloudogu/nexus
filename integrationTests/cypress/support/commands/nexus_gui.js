const MANDATORY_TELEMETRY_STEP = "MandatoryTelemetryAcknowledgement"
const MAX_WIZARD_CLICKS = 10

/**
 * Hides the telemetry acknowledgement step (Nexus 3.97+), which is left to the admin.
 */
const skipMandatoryTelemetryAcknowledgement = () => {
    cy.intercept("GET", "**/service/rest/internal/ui/onboarding", (req) => {
        req.continue((res) => {
            if (Array.isArray(res.body)) {
                res.body = res.body.filter(step => step.type !== MANDATORY_TELEMETRY_STEP)
            }
        })
    })
}

/**
 * Clicks through the onboarding wizard until it closes, accepting the EULA if asked.
 */
const finishOnboardingWizard = (clicksLeft = MAX_WIZARD_CLICKS) => {
    cy.get("body").then(body => {
        if (body.find('[data-testid="onboarding-wizard__root"]').length === 0) {
            return
        }
        if (clicksLeft === 0) {
            throw new Error("the onboarding wizard did not close")
        }
        const eulaCheckbox = body.find('[data-testid="eula-step__accept-checkbox"]')
        if (eulaCheckbox.length > 0 && eulaCheckbox.attr("aria-checked") !== "true") {
            cy.get('[data-testid="eula-step__accept-checkbox"]').click()
        }
        cy.get('[data-testid="onboarding-wizard__action"]').should("be.enabled").click()
        cy.wait(1000)
        finishOnboardingWizard(clicksLeft - 1)
    })
}

/**
 * Reloads the page and finishes the onboarding wizard if Nexus shows it.
 */
const fullyLoadPageAndClosePopups = () => {
    cy.reload(true)
    cy.get('[data-analytics-id="nxrm-header-user-menu"]', {timeout: 30000}).should("exist");

    // the wizard mounts after the header, so it is not there yet when the header appears
    cy.wait(2000)

    finishOnboardingWizard()
};

Cypress.Commands.add("skipMandatoryTelemetryAcknowledgement", skipMandatoryTelemetryAcknowledgement);
Cypress.Commands.add("fullyLoadPageAndClosePopups", fullyLoadPageAndClosePopups);
