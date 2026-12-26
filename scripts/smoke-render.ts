#!/usr/bin/env bun
// Helm post-renderer for scripts/smoke.sh: trusts only the disposable sink's CA (production uses
// the system bundle), and sends self-telemetry every 5 s and probes startup every second, so the
// smoke test doesn't wait for production's intervals (tests/chart.test.ts checks the 60 s one).
const selfTelemetry = "interval: 60000";
const documents = (await Bun.stdin.text()).split(/^---\s*$/m).map((text) => {
  const doc = Bun.YAML.parse(text) as any;
  if (!["DaemonSet", "Deployment"].includes(doc?.kind)) return text.replaceAll(selfTelemetry, "interval: 5000");
  const pod = doc.spec.template.spec;
  const collector = pod.containers.find((c: any) => c.name === "collector");
  collector.startupProbe.periodSeconds = 1;
  collector.env.push({ name: "SSL_CERT_FILE", value: "/test-ca/ca.crt" });
  collector.volumeMounts.push({ name: "test-ca", mountPath: "/test-ca", readOnly: true });
  pod.volumes.push({ name: "test-ca", configMap: { name: "sink-ca" } });
  return Bun.YAML.stringify(doc, null, 2) + "\n";
});
console.log(documents.join("---\n"));
