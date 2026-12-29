const OnChange = require("@s/core/config").OnChange
const WindShrine = require("@s/features/wind_shrine")
const BeequipsToggle = require("@s/listeners/functions/beequips")
const WaxPredictorToggle = require("@s/listeners/functions/wax_predictor")

OnChange("windshrine_check_favour", WindShrine.CheckFavour)

OnChange("bq_real_pot", BeequipsToggle)
OnChange("bq_wax_predictor", WaxPredictorToggle)

return true
