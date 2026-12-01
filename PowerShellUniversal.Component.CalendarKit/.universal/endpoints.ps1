$eventCollectionParameters = @{
    Url = '/calendarkit/events'
    Method = @('GET', 'POST')
    Authentication = $true
    Endpoint = {
        $moduleParameters = @{ Name = 'PowerShellUniversal.Component.CalendarKit'; ErrorAction = 'Stop' }
        Import-Module @moduleParameters
        $apiParameters = @{ Method = $Method; Body = $Body; Identity = $Identity; Roles = @($Roles) }
        Invoke-UDCalendarApi @apiParameters
    }
}
New-PSUEndpoint @eventCollectionParameters

$eventItemParameters = @{
    Url = '/calendarkit/events/:id'
    Method = @('GET', 'PUT', 'PATCH', 'DELETE')
    Authentication = $true
    Endpoint = {
        $moduleParameters = @{ Name = 'PowerShellUniversal.Component.CalendarKit'; ErrorAction = 'Stop' }
        Import-Module @moduleParameters
        $apiParameters = @{ Method = $Method; Body = $Body; Id = $Id; Identity = $Identity; Roles = @($Roles) }
        Invoke-UDCalendarApi @apiParameters
    }
}
New-PSUEndpoint @eventItemParameters

$calendarCollectionParameters = @{
    Url = '/calendarkit/calendars'
    Method = @('GET', 'POST')
    Authentication = $true
    Endpoint = {
        $moduleParameters = @{ Name = 'PowerShellUniversal.Component.CalendarKit'; ErrorAction = 'Stop' }
        Import-Module @moduleParameters
        $apiParameters = @{ Method = $Method; Body = $Body; Identity = $Identity; Roles = @($Roles) }
        Invoke-UDCalendarManagementApi @apiParameters
    }
}
New-PSUEndpoint @calendarCollectionParameters

$calendarItemParameters = @{
    Url = '/calendarkit/calendars/:calendarId'
    Method = @('GET', 'PUT', 'DELETE')
    Authentication = $true
    Endpoint = {
        $moduleParameters = @{ Name = 'PowerShellUniversal.Component.CalendarKit'; ErrorAction = 'Stop' }
        Import-Module @moduleParameters
        $apiParameters = @{ Method = $Method; Body = $Body; Id = $calendarId; Identity = $Identity; Roles = @($Roles) }
        Invoke-UDCalendarManagementApi @apiParameters
    }
}
New-PSUEndpoint @calendarItemParameters

$calendarEventsParameters = @{
    Url = '/calendarkit/calendars/:calendarId/events'
    Method = @('GET', 'POST')
    Authentication = $true
    Endpoint = {
        $moduleParameters = @{ Name = 'PowerShellUniversal.Component.CalendarKit'; ErrorAction = 'Stop' }
        Import-Module @moduleParameters
        $apiParameters = @{ Method = $Method; Body = $Body; CalendarId = $calendarId; Identity = $Identity; Roles = @($Roles) }
        Invoke-UDCalendarApi @apiParameters
    }
}
New-PSUEndpoint @calendarEventsParameters

$calendarEventParameters = @{
    Url = '/calendarkit/calendars/:calendarId/events/:id'
    Method = @('GET', 'PUT', 'PATCH', 'DELETE')
    Authentication = $true
    Endpoint = {
        $moduleParameters = @{ Name = 'PowerShellUniversal.Component.CalendarKit'; ErrorAction = 'Stop' }
        Import-Module @moduleParameters
        $apiParameters = @{ Method = $Method; Body = $Body; Id = $Id; CalendarId = $calendarId; Identity = $Identity; Roles = @($Roles) }
        Invoke-UDCalendarApi @apiParameters
    }
}
New-PSUEndpoint @calendarEventParameters
