package com.rzd.dispatcher.main.config;

import com.netflix.discovery.shared.transport.jersey.TransportClientFactories;
import com.netflix.discovery.shared.transport.jersey3.Jersey3TransportClientFactories;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Primary;

@Configuration
public class EurekaClientConfig {

    @Bean
    @Primary
    public TransportClientFactories<?> jersey3TransportClientFactories() {
        return Jersey3TransportClientFactories.getInstance();
    }
}