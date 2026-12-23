const COMMAND_CATALOG = TORQUE_CMD_MESSAGES
const DEFAULT_LIMITS = (-200.0,200.0)

# Configure TX/RX independently. A physical bus usually uses one interface.
# Separate virtual interfaces are useful when testing on the same Linux host.
function gateway_routes(bus,role; limits=DEFAULT_LIMITS)
    output,input = role_groups(role)
    if role == :plant
        tx = SRTCANGateway.TransmitRoute(bus,output,STATE_OUTPUT_MESSAGES)
        rx = SRTCANGateway.ReceiveRoute(bus,input,:gateway,COMMAND_CATALOG;limits)
    else
        tx = SRTCANGateway.TransmitRoute(bus,output,COMMAND_CATALOG;limits)
        rx = SRTCANGateway.ReceiveRoute(bus,input,:gateway,STATE_OUTPUT_MESSAGES)
    end
    tx,rx
end

function run_gateway!(bus,role; interface, receive_interface=interface,
                      physical=false, stop=()->false, limits=DEFAULT_LIMITS)
    tx,rx = gateway_routes(bus,role;limits)
    tx_device = SRTCANGateway.open_can(interface;physical)
    rx_device = tx_device
    try
        if receive_interface != interface
            rx_device = SRTCANGateway.open_can(receive_interface;physical)
        end
        SRTCANGateway.run_gateway!(tx,rx,tx_device,rx_device;stop)
    finally
        try
            rx_device === tx_device || SRTCANGateway.close_can(rx_device)
        finally
            SRTCANGateway.close_can(tx_device)
        end
    end
end
