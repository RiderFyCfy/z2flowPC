-- RFC 7323 clean unscaled window for GooglevideoWS:
-- Stripping TCP_KIND_SCALE from outgoing SYN forces the server to omit Window Scale
-- in SYN-ACK, so BOTH client and server negotiate scale=0 (64 KB unscaled).
function wssize_strip_scale(ctx, desync)
    local tcp = desync.dis and desync.dis.tcp
    if not tcp then
        if not desync.dis.icmp then instance_cutoff_shim(ctx, desync) end
        return
    end
    direction_cutoff_opposite(ctx, desync)
    if not desync.outgoing then return end
    local flags = bitand(tcp.th_flags, TH_SYN + TH_ACK + TH_RST)
    if flags == TH_SYN and tcp.options then
        local idx = find_tcp_option(tcp.options, TCP_KIND_SCALE)
        if idx then
            table.remove(tcp.options, idx)
            instance_cutoff_shim(ctx, desync)
            return VERDICT_MODIFY
        end
    end
    instance_cutoff_shim(ctx, desync)
end