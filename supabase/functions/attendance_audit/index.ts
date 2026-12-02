// Supabase Edge Function: attendance_audit
// Dispatches audit logs and push notifications for attendance transitions

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseClient = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? ""
    );

    const { employeeId, eventType, details } = await req.json();

    // Insert into audit logs
    await supabaseClient.from("audit_logs").insert({
      user_id: employeeId,
      action: eventType,
      entity: "attendance_session",
      payload: details,
    });

    // Check if break exceeded 75 min (60m standard + 15m grace) for excess break record
    if (eventType === "check_break_allowance") {
      const breakMinutes = details.totalBreakMinutes || 0;
      if (breakMinutes > 75) {
        await supabaseClient.from("notifications").insert({
          employee_id: employeeId,
          title: "Excess Break Recorded",
          message: `Your total break for today is ${breakMinutes} minutes, which exceeds the daily break allowance.`,
          notification_type: "excess_break",
        });
      } else if (breakMinutes >= 60) {
        await supabaseClient.from("notifications").insert({
          employee_id: employeeId,
          title: "Break Allowance Reached",
          message: "You have used your 60-minute daily standard break allowance.",
          notification_type: "break_allowance_reached",
        });
      }
    }

    return new Response(JSON.stringify({ status: "success" }), {
      headers: { ...corsHeaders, "Content-Type": "application/json" },
      status: 200,
    });
  } catch (error) {
    return new Response(JSON.stringify({ error: (error as Error).message }), {
      headers: { ...corsHeaders, "Content-Type": "application/json" },
      status: 400,
    });
  }
});

