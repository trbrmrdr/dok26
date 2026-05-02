import { useCallback, useEffect, useMemo, useState } from "react";
import {
  Alert,
  Box,
  Button,
  Chip,
  FormControlLabel,
  Stack,
  Switch,
  TextField,
  Typography
} from "@mui/material";
import { Loading, useNotify } from "react-admin";
import { adminApiUrl, adminHttpClient } from "../../utils/adminApi";
import {
  phoneConfigFormFromPolicy,
  phoneConfigPayloadFromForm,
  phoneConfigPreset,
  phoneConfigSignature,
  phoneConfigSummaryRows
} from "./policyModel";
import type { PhoneConfigFormState, PolicyPresetMode, PolicyResponse } from "./types";

const numericFields: Array<[keyof PhoneConfigFormState, string, string]> = [
  ["latestSyncSeconds", "Watch refresh stale after", "sec"],
  ["gpsIntervalSeconds", "GPS capture interval", "sec"],
  ["gpsAccuracyTargetM", "GPS accuracy", "m"],
  ["gpsRetryPoorAccuracySeconds", "Poor accuracy retry", "sec"],
  ["gpsMinDistanceM", "GPS min distance", "m"],
  ["uploadIntervalSeconds", "Upload interval", "sec"],
  ["uploadMaxChunkSize", "Max chunk", "rows"],
  ["appUpdateCheckIntervalSeconds", "Update check", "sec"]
];

const moduleToggles: Array<[keyof PhoneConfigFormState, string]> = [
  ["gps", "GPS"],
  ["healthConnect", "Health Connect"],
  ["ble", "BLE/watch"],
  ["upload", "Upload"],
  ["appUpdate", "App update"],
  ["appUpdateAutoDownload", "Auto download"],
  ["appUpdateAutoInstall", "Auto install"]
];

const presetLabels: Array<[PolicyPresetMode, string, "contained" | "outlined", "primary" | "warning"]> = [
  ["fast", "Fast collect", "contained", "primary"],
  ["normal", "Normal", "outlined", "primary"],
  ["battery", "Battery saver", "outlined", "primary"],
  ["paused", "Pause sensors", "outlined", "warning"]
];

const SummaryGrid = ({
  form,
  title
}: {
  form: PhoneConfigFormState;
  title: string;
}) => (
  <Stack spacing={1}>
    <Typography sx={{ fontSize: 14, fontWeight: 700 }}>{title}</Typography>
    <Box sx={{ display: "grid", gap: 1, gridTemplateColumns: "repeat(auto-fit, minmax(170px, 1fr))" }}>
      {phoneConfigSummaryRows(form).map(([label, value]) => (
        <Box
          key={label}
          sx={{
            border: "1px solid",
            borderColor: "divider",
            borderRadius: 1,
            minWidth: 0,
            p: 1.25
          }}
        >
          <Typography sx={{ color: "text.secondary", fontSize: 12 }}>{label}</Typography>
          <Typography sx={{ fontSize: 14, fontWeight: 700, overflowWrap: "anywhere" }}>
            {value}
          </Typography>
        </Box>
      ))}
    </Box>
  </Stack>
);

export const PhoneConfigPanel = ({ deviceId }: { deviceId: string }) => {
  const notify = useNotify();
  const [savedForm, setSavedForm] = useState<PhoneConfigFormState | null>(null);
  const [draftForm, setDraftForm] = useState<PhoneConfigFormState>(() =>
    phoneConfigFormFromPolicy(null)
  );
  const [isLoading, setIsLoading] = useState(true);
  const [isSaving, setIsSaving] = useState(false);
  const policyUrl = `${adminApiUrl}/devices/${encodeURIComponent(deviceId)}/policy`;

  const loadPolicy = useCallback(() => {
    setIsLoading(true);
    adminHttpClient(policyUrl)
      .then(({ json }) => {
        const policy = ((json as PolicyResponse)?.policy || null) as Record<string, any> | null;
        const form = phoneConfigFormFromPolicy(policy);
        setSavedForm(form);
        setDraftForm(form);
      })
      .catch((error) => {
        notify(error?.message || "Failed to load phone configuration", { type: "warning" });
      })
      .finally(() => setIsLoading(false));
  }, [notify, policyUrl]);

  useEffect(() => {
    loadPolicy();
  }, [loadPolicy]);

  const hasUnsavedChanges = useMemo(() => {
    return savedForm != null && phoneConfigSignature(savedForm) !== phoneConfigSignature(draftForm);
  }, [draftForm, savedForm]);

  const updateField = (key: keyof PhoneConfigFormState, value: string | boolean) => {
    setDraftForm((current) => ({ ...current, [key]: value }));
  };

  const applyPreset = (mode: PolicyPresetMode) => {
    setDraftForm((current) => phoneConfigPreset(current, mode));
  };

  const resetDraft = () => {
    if (savedForm) {
      setDraftForm(savedForm);
    }
  };

  const savePolicy = () => {
    setIsSaving(true);
    adminHttpClient(policyUrl, {
      method: "PATCH",
      body: JSON.stringify({ policy: phoneConfigPayloadFromForm(draftForm) })
    })
      .then(({ json }) => {
        const policy = ((json as PolicyResponse)?.policy || null) as Record<string, any> | null;
        const form = phoneConfigFormFromPolicy(policy);
        setSavedForm(form);
        setDraftForm(form);
        notify("Phone configuration saved", { type: "success" });
      })
      .catch((error) => {
        notify(error?.message || "Failed to save phone configuration", { type: "warning" });
      })
      .finally(() => setIsSaving(false));
  };

  if (isLoading || !savedForm) {
    return <Loading />;
  }

  return (
    <Stack spacing={2}>
      <Stack alignItems="center" direction="row" flexWrap="wrap" gap={1}>
        <Chip
          color={hasUnsavedChanges ? "warning" : "success"}
          label={hasUnsavedChanges ? "Unsaved changes" : "Saved"}
          size="small"
        />
        <Typography sx={{ color: "text.secondary", fontSize: 13 }}>
          Current server revision: {savedForm.revision || "-"}
        </Typography>
      </Stack>

      {hasUnsavedChanges ? (
        <Alert severity="warning">
          The form contains a draft configuration. It is not active on the phone until you save it.
        </Alert>
      ) : null}

      <SummaryGrid form={savedForm} title="Current server config" />
      {hasUnsavedChanges ? <SummaryGrid form={draftForm} title="Draft to save" /> : null}

      <Stack direction="row" flexWrap="wrap" gap={1}>
        {presetLabels.map(([mode, label, variant, color]) => (
          <Button
            color={color}
            key={mode}
            onClick={() => applyPreset(mode)}
            size="small"
            variant={variant}
          >
            {label}
          </Button>
        ))}
      </Stack>

      <Box sx={{ display: "grid", gap: 1.5, gridTemplateColumns: "repeat(auto-fit, minmax(180px, 1fr))" }}>
        <TextField
          label="Revision"
          onChange={(event) => updateField("revision", event.target.value)}
          size="small"
          value={draftForm.revision}
        />
        {numericFields.map(([key, label, suffix]) => (
          <TextField
            helperText={suffix}
            key={key}
            label={label}
            onChange={(event) => updateField(key, event.target.value)}
            size="small"
            type="number"
            value={draftForm[key] as string}
          />
        ))}
        <TextField
          label="APK metadata URL"
          onChange={(event) => updateField("appUpdateMetadataUrl", event.target.value)}
          size="small"
          value={draftForm.appUpdateMetadataUrl}
        />
      </Box>

      <Stack direction="row" flexWrap="wrap" gap={1}>
        {moduleToggles.map(([key, label]) => (
          <FormControlLabel
            control={
              <Switch
                checked={Boolean(draftForm[key])}
                onChange={(event) => updateField(key, event.target.checked)}
              />
            }
            key={key}
            label={label}
          />
        ))}
      </Stack>

      <Box sx={{ display: "grid", gap: 1.5, gridTemplateColumns: "repeat(auto-fit, minmax(220px, 1fr))" }}>
        <TextField
          label="Notice ID"
          onChange={(event) => updateField("noticeId", event.target.value)}
          size="small"
          value={draftForm.noticeId}
        />
        <TextField
          label="Notice title"
          onChange={(event) => updateField("noticeTitle", event.target.value)}
          size="small"
          value={draftForm.noticeTitle}
        />
        <TextField
          label="Notice body"
          multiline
          onChange={(event) => updateField("noticeBody", event.target.value)}
          size="small"
          value={draftForm.noticeBody}
        />
      </Box>

      <Stack direction="row" flexWrap="wrap" gap={1}>
        <Button
          disabled={isSaving || !hasUnsavedChanges}
          onClick={savePolicy}
          variant="contained"
        >
          Save configuration
        </Button>
        <Button disabled={isSaving || !hasUnsavedChanges} onClick={resetDraft} variant="outlined">
          Reset to current
        </Button>
        <Button disabled={isSaving} onClick={loadPolicy} variant="outlined">
          Reload current
        </Button>
      </Stack>
    </Stack>
  );
};
